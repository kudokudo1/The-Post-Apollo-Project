#!/usr/bin/env python3
"""Exercise hot-swap and Favorite Play against private MPD + null audio."""
from __future__ import annotations

import os
from pathlib import Path
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import time
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from dedicated_hifi_owner import OwnedLocalController
from headless_mpd import MpdBackend


class PrivateMpd(MpdBackend):
    def __init__(self, path):
        super().__init__()
        self.path = path

    def connect(self):
        c = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        c.settimeout(self.timeout)
        c.connect(str(self.path))
        return c


def silent_wave(path):
    data_len = 48000 * 2 * 20
    with path.open("wb") as sample:
        sample.write(struct.pack("<4sI4s4sIHHIIHH4sI", b"RIFF", 36 + data_len, b"WAVE",
                                 b"fmt ", 16, 1, 1, 48000, 96000, 2, 16, b"data", data_len))
        sample.truncate(44 + data_len)


def wait_for(fn):
    deadline = time.monotonic() + 6
    while time.monotonic() < deadline:
        value = fn()
        if value:
            return value
        time.sleep(.05)
    raise AssertionError("Timed out waiting for private Library evidence")


@unittest.skipUnless(shutil.which("mpd") and shutil.which("ffmpeg"), "Private MPD and FFmpeg required")
class LibraryFolderHandoff(unittest.TestCase):
    def test_hot_swap_preserves_playback_and_plays_exact_saved_mp4_on_request(self):
        with tempfile.TemporaryDirectory(prefix="apollo-library-test-") as scratch:
            root = Path(scratch).resolve()
            a, b = root / "old", root / "new folder"
            a.mkdir()
            b.mkdir()
            (root / "playlists").mkdir()
            silent_wave(a / "first.wav")
            silent_wave(a / "queued.wav")
            silent_wave(b / "ordinary song.wav")
            mp4 = b / "favorite clip.mp4"
            subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-f", "lavfi", "-i",
                            "color=c=black:s=64x48:r=10", "-i", str(b / "ordinary song.wav"),
                            "-c:v", "mpeg4", "-c:a", "aac", "-t", "8", str(mp4)], check=True, timeout=8)
            (b / "escaped.wav").symlink_to(a / "first.wav")
            socket_path = root / "mpd.sock"
            config = root / "mpd.conf"
            config.write_text(f'''music_directory "{a}"
playlist_directory "{root / "playlists"}"
db_file "{root / "index"}"
bind_to_address "{socket_path}"
follow_inside_symlinks "no"
follow_outside_symlinks "no"
audio_output {{
 type "null"
 name "Private test output"
}}
''')
            with (root / "log").open("wb") as log:
                proc = subprocess.Popen(["mpd", "--no-daemon", "--stderr", str(config)],
                                        stdin=subprocess.DEVNULL, stdout=log, stderr=log,
                                        env={**os.environ, "HOME":str(root)})
                try:
                    wait_for(socket_path.is_socket)
                    backend = PrivateMpd(socket_path)
                    backend.command("update")
                    wait_for(lambda: "file: first.wav" in backend.command("listall"))
                    controller = OwnedLocalController(backend, None, music=a)

                    def call(op, **args):
                        reply = controller.request({"version":1, "op":op, "args":args})
                        self.assertTrue(reply["ok"], reply)
                        return reply["result"]

                    ref = lambda name: {"source":"local-mpd","kind":"track","id":name}
                    call("load", ref=ref("first.wav"))
                    call("play")
                    call("load", ref=ref("queued.wav"))
                    before = backend.observe()
                    old_queue = backend.queue()
                    self.assertEqual(before["state"], "play")
                    self.assertEqual(before["current"]["ref"]["id"], "first.wav")
                    self.assertEqual(len(old_queue), 2)
                    call("library_folder_set", folder=str(b))
                    new = wait_for(lambda: (s if (s := call("snapshot"))["libraryFolder"]["state"] == "ready" else None))
                    self.assertEqual(new["libraryFolder"]["activeFolder"], str(b))
                    self.assertEqual({Path(i["ref"]["id"]).name for i in new["browse"]["items"]},
                                     {"ordinary song.wav","favorite clip.mp4"})
                    self.assertEqual(backend.queue(), old_queue)
                    still = backend.observe()
                    self.assertEqual((still["state"], still["current"]["queueId"]),
                                     ("play", before["current"]["queueId"]))
                    reply = controller.request({"version":1, "op":"library_favorite_play",
                        "args":{"folder":str(a), "file":str(mp4)}})
                    self.assertFalse(reply["ok"])
                    self.assertEqual(backend.queue(), old_queue)

                    ordinary = call("load", ref=ref(str(b / "ordinary song.wav")))
                    self.assertEqual(backend.observe()["current"]["ref"]["id"], "first.wav")
                    self.assertEqual(backend.queue()[-1]["ref"], ordinary["loaded"]["ref"])
                    call("library_favorite_play", folder=str(b), file=str(mp4))
                    now = backend.observe()
                    self.assertEqual(now["state"], "play")
                    self.assertEqual(now["current"]["ref"]["id"], str(mp4))
                    self.assertEqual(backend.queue()[:2], old_queue)
                    self.assertEqual(len(backend.queue()), 4)
                    self.assertEqual(call("search", source="local-mpd", query="favorite")["browse"]["items"][0]["ref"]["id"], str(mp4))

                    # The deck's Minus uses the existing owned-only bridge and
                    # queue ID; it never removes the playing track or a file.
                    active_id = str(now["current"]["queueId"])
                    queued_id = str(old_queue[0]["queueId"])
                    rejected = controller.request({"version": 1, "op": "queue_remove",
                                                   "args": {"queueId": active_id}})
                    self.assertFalse(rejected["ok"])
                    self.assertEqual(rejected["error"]["code"], "ACTIVE_TRACK")
                    self.assertEqual(call("queue_remove", queueId=queued_id)["removed"], queued_id)
                    self.assertEqual(len(backend.queue()), 3)
                    self.assertEqual(str(backend.observe()["current"]["queueId"]), active_id)
                    self.assertEqual(backend.observe()["state"], "play")
                    self.assertTrue((a / "first.wav").exists())

                    # The next cassette changes browsing while the previous cue
                    # stays loaded in MPD. Only its explicit Play starts a new one.
                    call("stop")
                    before_tape = backend.queue()
                    call("library_folder_set", folder=str(a))
                    wait_for(lambda: (snap if (snap := call("snapshot"))["libraryFolder"]["state"] == "ready"
                                      and snap["libraryFolder"]["activeFolder"] == str(a) else None))
                    self.assertEqual(backend.observe()["state"], "stop")
                    self.assertEqual(backend.queue(), before_tape)
                    stamp = lambda: {"ownerEpoch": controller.owner_epoch, "generation": controller.generation}
                    def cassette(folder, expected):
                        return controller.request({"version":1,"op":"library_cassette_play",
                                                   "args":{"folder":str(folder),"expectedController":expected}})
                    self.assertEqual(cassette(b, stamp())["error"]["code"], "STALE_TAPE_A")
                    self.assertEqual(cassette(a, {"ownerEpoch":"0"*32,"generation":0})["error"]["code"], "STALE_TAPE_A")
                    self.assertEqual(backend.observe()["state"], "stop")
                    chosen = cassette(a, stamp())
                    self.assertTrue(chosen["ok"], chosen)
                    first = str(a / "first.wav")
                    self.assertEqual(controller.folder_catalog.cassette_ref(chosen["result"]["loaded"]["ref"])["id"], first)
                    self.assertEqual(controller.folder_catalog.cassette_ref(backend.observe()["current"]["ref"])["id"], first)
                    self.assertEqual(backend.queue()[:-1], before_tape)
                    self.assertTrue(cassette(a, stamp())["ok"])
                    self.assertEqual(controller.folder_catalog.cassette_ref(backend.observe()["current"]["ref"])["id"], first)
                    self.assertEqual(len(backend.queue()), len(before_tape) + 1)
                finally:
                    proc.terminate()
                    proc.wait(timeout=4)


if __name__ == "__main__":
    unittest.main()
