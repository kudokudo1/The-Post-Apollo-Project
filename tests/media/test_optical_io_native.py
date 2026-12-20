"""Private graph witness: same MPD class, independent exact owners and captured spectra."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import subprocess
import sys
import time
import wave

import test_socket_defined_audio_patch as f

REPO = Path(__file__).resolve().parents[2]
MEDIA = REPO / "scripts/media"
AUDIO = REPO / "scripts/audio"
sys.path[:0] = [str(MEDIA), str(AUDIO)]
from audio_io_owner import resolve_output
from hifi_owner_identity import birth_ticks
from media_controller_cli import send

# The disposable graph is intentionally not systemd socket-activated. Scope
# substitution to its graph admission only; the actual owner still runs its
# exact controller, pinned socket, distinct MPD stream and virtual sink.
OWNER_START = r"""
import os
from pathlib import Path
import sys
from contextlib import contextmanager
from media_deck_patch import assert_private_graph
import dedicated_hifi_owner as owner
@contextmanager
def pin(runtime, root):
    assert_private_graph()
    os.link(runtime / "pipewire-0", root / "pipewire-0")
    yield None
owner.pin_graph = pin
owner.exited = lambda _: False
if sys.argv[2] == "optical":
    owner.run(Path(sys.argv[1]), None, None, optical=True)
else:
    owner.run(Path(sys.argv[1]), "isolated-library-audio", int(sys.argv[2]))
"""


def main():
    f.assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    music = runtime / "music"
    music.mkdir()
    tones = {"library": (220, 330), "optical": (440, 660)}
    for key, pair in tones.items():
        raw = runtime / f"{key}.raw"
        f.make_tone(raw, *pair)
        with wave.open(str(music / f"{key}.wav"), "wb") as w:
            w.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
            w.writeframes(raw.read_bytes())

    def run_owner(stack, target, basename):
        log = runtime / (basename + ".log")
        pythonpath = os.pathsep.join([str(MEDIA), str(AUDIO)])
        proc = f.start(stack, ["/usr/bin/env", f"PYTHONPATH={pythonpath}", sys.executable,
                               "-B", "-c", OWNER_START, str(music), str(target)],
                       stdout=stack.enter_context(log.open("wb")))
        path = runtime / "post-apollo-media" / (basename + ".sock")
        f.wait_for(lambda: path.is_socket() or proc.poll() is not None)
        assert proc.poll() is None, log.read_text()
        token = f"{proc.pid}:{birth_ticks(proc.pid)}"

        def query(op, args=None):
            reply = send(path, op, args, owner_peer=token)
            assert reply["ok"], (reply, log.read_text())
            return reply["result"]

        return query

    def load(ask, name, *, optical=False):
        ref = {"source": "local-mpd", "kind": "track", "id": f"{name}.wav"}
        state = ask("snapshot")
        expected = {key: state[key] for key in ("ownerEpoch", "generation")}
        guard = {"opticalSeat": True, "expectedController": expected} if optical else {}
        loaded = ask("load", {"ref": ref, **guard})["loaded"]
        assert ask("snapshot")["session"]["state"] in ("stop", "unloaded")
        active = ask("snapshot")
        guard = ({"opticalSeat": True,
                  "expectedController": {key: active[key] for key in expected},
                  "expectedLoaded": {"queueId": loaded["queueId"], "ref": ref}}
                 if optical else {})
        return guard

    with ExitStack() as stack:
        f.command("pw-cli", "create-node", "adapter",
                  "{ factory.name=support.null-audio-sink node.name=isolated-library-audio "
                  "media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }")
        separate = f.eventually_endpoint("isolated-library-audio")
        library = run_owner(stack, separate.serial, "owned-hifi")
        optical = run_owner(stack, "optical", "owned-optical")
        time.sleep(.6)
        guard = load(library, "library")
        library("play", guard)
        guard = load(optical, "optical", optical=True)
        assert library("snapshot")["session"]["state"] == "play"
        export = runtime / "post-apollo-media" / "owned-optical.audio.json"
        port = "optical:line-out"
        epoch = json.loads(export.read_text())["audioOutputs"][port]["epoch"]
        assert resolve_output(f.graph(), port, epoch).serial != str(separate.serial)
        try:
            resolve_output(f.graph(), port, "0" * 32)
        except ValueError:
            pass
        else:
            raise AssertionError("stale Optical producer accepted")

        optical("play", guard)
        takes = runtime / "takes"
        recorder = f.start(stack, [sys.executable, str(AUDIO / "hifi_record_take.py"),
            "--record-patch", port, epoch, "--directory", str(takes)],
            stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        time.sleep(1.6)
        result, _ = recorder.communicate(b"stop\n", timeout=5)
        assert recorder.returncode == 0, result
        with wave.open(str(next(takes.glob("*.wav"))), "rb") as w:
            frames = w.readframes(w.getnframes())[-19200:]
            assert min(f.measure(frames, tones["optical"])) > 1500
            assert max(f.measure(frames, tones["library"])) < 250
        status = library("snapshot")["session"]
        assert status["state"] == "play" and status["current"]["ref"]["id"] == "library.wav", status
    print("OPTICAL_IO_PASS: exact independent MPD streams, no autoplay, stale epoch rejects, isolated real capture")


if __name__ == "__main__":
    main()
