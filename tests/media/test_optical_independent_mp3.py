"""Exact foreign-folder disc seating with synthetic media, no audio device."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from dedicated_hifi_owner import OwnedLocalController
from headless_mpd import MediaBackendError
from optical_take_lease import OpticalTakeLease
from credenza_media_source import fingerprint


class Queue:
    id = "private-test-queue"
    def __init__(self):
        self.rows = []
        self.state = "unloaded"
        self.calls = []

    def observe(self):
        return {"state": self.state, "queueLength": len(self.rows),
                "current": self.rows[0] if self.state == "play" else None}

    def queue(self):
        return list(self.rows)

    def add(self, uri):
        from urllib.parse import unquote, urlsplit
        alias = unquote(urlsplit(uri).path)
        self.rows.append({"queueId": "3", "ref": {"id": alias}})
        self.state = "stop"
        return "3"

    def command(self, action, *args):
        self.calls.append((action, *args))
        return ["single: 0"] if action == "status" else []

    def play_id(self, queue_id):
        self.calls.append(("play", queue_id))
        self.state = "play"

    def transport(self, action):
        self.calls.append((action,))
        self.state = action

    def remove(self, queue_id):
        self.rows = [row for row in self.rows if row["queueId"] != queue_id]


class OpticalIndependentMp3Test(unittest.TestCase):
    def test_foreign_folder_exact_cue_and_eject(self):
        with tempfile.TemporaryDirectory() as root_name:
            root = Path(root_name)
            folder = root / "shelf"
            folder.mkdir()
            song = folder / "Synthetic Disc.mp3"
            subprocess.run(["/usr/bin/ffmpeg", "-nostdin", "-v", "error", "-f", "lavfi", "-i",
                            "sine=frequency=420:duration=0.25", str(song)], check=True)
            queue = Queue()
            lease = OpticalTakeLease(queue, root / "absent-recorder", root)
            controller = OwnedLocalController(queue, None, optical_take=lease)
            request = {"action": "seat-shelf-mp3", "path": str(song), "folder": str(folder),
                       "identity": fingerprint(song.stat())}
            ready = controller.exchange_optical_take(request)
            self.assertEqual(ready["state"], "stop")
            self.assertEqual(ready["ticket"][1:], [song.as_uri(), request["identity"]])
            self.assertEqual(queue.calls, [])
            self.assertEqual(Path(queue.rows[0]["ref"]["id"]).read_bytes(), song.read_bytes())
            with self.assertRaises(MediaBackendError):
                controller.exchange_optical_take(request)
            with self.assertRaises(MediaBackendError):
                controller.exchange_optical_take({"action": "play", "ticket": ["wrong"]})
            self.assertEqual(queue.calls, [])
            controller.exchange_optical_take({"action": "play", "ticket": ready["ticket"]})
            self.assertEqual(queue.state, "play")
            song.rename(folder / "replacement.mp3")
            self.assertTrue(lease.expire_if_changed())
            self.assertEqual(queue.rows, [])
            self.assertEqual(queue.state, "stop")
            self.assertEqual(os.listdir(root), ["shelf"])
            self.assertTrue((folder / "replacement.mp3").exists())
            with self.assertRaises(MediaBackendError):
                controller.exchange_optical_take(request)


if __name__ == "__main__":
    unittest.main()
