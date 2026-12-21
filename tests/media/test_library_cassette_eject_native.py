"""A private MPD graph; exact Tape A unload never stops a bystander."""
import os
from pathlib import Path
import socket
import subprocess
import sys
import time
import wave

from dedicated_hifi_owner import OwnedLocalController
from headless_mpd import MediaBackendError, MpdBackend


def main(root):
    music = root / "folder"
    music.mkdir()
    for name in ("owned.wav", "bystander.wav"):
        with wave.open(str(music / name), "wb") as track:
            track.setparams((1, 2, 48000, 0, "NONE", "uncompressed"))
            track.writeframes(bytes(48000 * 2 * 4))
    internal = root / "mpd.sock"
    sink = root / "isolated-pcm"
    os.mkfifo(sink)
    reader = os.open(sink, os.O_RDONLY | os.O_NONBLOCK)
    config = root / "mpd.conf"
    config.write_text(f'music_directory "{music}"\ndb_file "{root}/db"\n'
                      f'bind_to_address "{internal}"\naudio_output {{\n type "fifo"\n'
                      f' name "Private Tape A"\n path "{sink}"\n format "48000:16:1"\n}}\n')

    class PrivateMpd(MpdBackend):
        def connect(self):
            sock = socket.socket(socket.AF_UNIX)
            sock.connect(str(internal))
            return sock

    mpd = subprocess.Popen(["/usr/bin/mpd", "--no-daemon", str(config)])
    try:
        for _ in range(100):
            if internal.is_socket():
                break
            time.sleep(.03)
        backend = PrivateMpd()
        backend.command("update")
        for _ in range(100):
            if backend.command("find", "file", "owned.wav") and backend.command("find", "file", "bystander.wav"):
                break
            time.sleep(.03)
        else:
            raise AssertionError("disposable cassette files did not index")
        ctl = OwnedLocalController(backend=backend,dedicated_gain=object(),music=music)
        ref = {"source":"local-mpd","kind":"track","id":"owned.wav"}
        bystander = backend.add("bystander.wav")
        opaque = ctl.dispatch("load",{"ref":ref})["loaded"]
        owning = {"queueId":opaque["queueId"],"ref":ref}
        ctl.dispatch("play",{"expectedLoaded":owning})

        def args(**override):
            return {"folder":str(music),"expectedLoaded":owning,
                    "expectedController":{"ownerEpoch":ctl.owner_epoch,"generation":ctl.generation},**override}

        def refused(code, request):
            try:
                ctl.dispatch("library_cassette_eject",request)
            except MediaBackendError as exc:
                assert exc.code == code, exc
            else:
                raise AssertionError("unsafe target was allowed")

        refused("STALE_TAPE_A", args(expectedController={"ownerEpoch":"0"*32,"generation":ctl.generation}))
        assert backend.observe()["state"] == "play"
        backend.play_id(bystander)
        refused("OTHER_LIBRARY_PLAYBACK",args())
        assert backend.observe()["state"] == "play"
        assert backend.observe()["current"]["queueId"] == bystander
        assert len(backend.queue()) == 2
        ctl.dispatch("play",{"expectedLoaded":owning})

        before = {p.name:p.read_bytes() for p in music.iterdir()}
        result = ctl.dispatch("library_cassette_eject",args())
        assert result["ejected"] == owning and result["session"]["state"] == "unloaded"
        assert backend.observe()["state"] == "stop"
        assert backend.queue()[0]["queueId"] == bystander and len(backend.queue()) == 1
        assert ctl.loaded is None and ctl.owned_active is None
        assert {p.name:p.read_bytes() for p in music.iterdir()} == before
        print("LIBRARY_CASSETTE_EJECT_PASS exact Stop+Unload, rejected stale and foreign, one bystander row unchanged")
    finally:
        mpd.terminate()
        mpd.wait()
        os.close(reader)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
