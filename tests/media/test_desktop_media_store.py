#!/usr/bin/env python3
"""Synthetic round-trip, exact provenance and atomicity; no desktop or audio."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch
import wave

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from desktop_media_store import DesktopMedia, invoke, take_identity


class DesktopMediaTest(unittest.TestCase):
    def setUp(self):
        self.temp = TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.path = self.root / "state" / "desktop-media-v1.json"
        self.takes = self.root / "hi-fi-takes"
        self.takes.mkdir(mode=0o700)
        self.take = self.takes / "Hi-Fi Take 2026-01-01 071503 a1234567.wav"
        with wave.open(str(self.take), "wb") as sample:
            sample.setparams((1, 2, 48000, 0, "NONE", "not compressed"))
            sample.writeframes(b"\0" * 256)
        self.take.chmod(0o600)
        self.folder = self.root / "Approved music folder"
        self.folder.mkdir()
        self.display = {"output": "HDMI-A-1", "screenWidth": 1920, "screenHeight": 1080}
        self.pose = {**self.display, "x": 730.25, "y": 490.5}
        self.receipt = {"kind": "take", "uri": self.take.as_uri(),
                        "identity": take_identity(self.take.lstat())}

        self.store = self.reopen()
        self.cassette = invoke(self.store,{"action": "prove-cassette",
                                           "folder": str(self.folder)})["receipt"]

    def reopen(self):
        return DesktopMedia(self.path, self.takes)

    def test_round_trip_never_touches_source_media(self):
        original = self.take.read_bytes()
        tid = invoke(self.store, {"action": "save", "receipt": self.receipt, "pose": self.pose,
                                 "size": 130, "savedId": None})["id"]
        cid = self.store.save(self.cassette, self.pose, .70)
        before = self.path.read_bytes()
        rows = invoke(self.reopen(), {"action": "restore", "displays": [self.display]})["items"]
        self.assertEqual(rows, [
            {"id": tid, "state": "ready", "receipt": self.receipt, "pose": self.pose, "size": 130},
            {"id": cid, "state": "ready", "receipt": self.cassette, "pose": self.pose, "size": .70},
        ])
        self.assertEqual(before, self.path.read_bytes())
        self.store.save(self.receipt, {**self.pose, "x": 33.25}, 130, tid)
        self.assertEqual(self.reopen().restore([self.display])[0]["pose"]["x"], 33.25)
        self.assertEqual(invoke(self.reopen(), {"action": "forget", "id": tid})["id"], tid)
        self.assertEqual(self.take.read_bytes(), original)
        self.assertTrue(self.folder.is_dir())
        self.assertEqual(len(self.reopen().restore([self.display])), 1)

    def test_resume_checks_exact_position_source_and_size(self):
        original = self.take.read_bytes()
        saved = self.store.save(self.receipt, self.pose, 130)
        other = self.store.save(self.cassette, self.pose, .70)
        moved_pose = {**self.pose, "x": 41, "y": 71}
        request = {"action": "forget", "id": saved, "receipt": self.receipt,
                   "pose": self.pose, "size": 130}
        self.store.save(self.receipt, moved_pose, 130, saved)
        with self.assertRaises(ValueError):
            invoke(self.reopen(), request)
        with self.assertRaises(ValueError):
            invoke(self.reopen(), {**request, "pose": moved_pose, "size": 131})
        with self.assertRaises(ValueError):
            invoke(self.reopen(), {**request, "id": other, "pose": moved_pose})
        parked = self.reopen().restore([self.display])
        self.assertEqual(parked[0]["pose"], moved_pose)
        self.assertEqual(invoke(self.reopen(), {**request, "pose": moved_pose}),
                         {"state": "forgotten", "id": saved})
        self.assertEqual([row["id"] for row in self.reopen().restore([self.display])], [other])
        self.assertEqual(self.take.read_bytes(), original)

    def test_cassette_resume_requires_exact_saved_placement_and_full_folder_fingerprint(self):
        cassette = self.store.save(self.cassette, self.pose, .70)
        take = self.store.save(self.receipt, self.pose, 130)
        request = {"action":"forget","id":cassette,"receipt":self.cassette,
                   "pose":self.pose,"size":.70}
        before = self.path.read_bytes()
        for wrong in ({"id":take},{"size":.71},{"pose":{**self.pose,"x":self.pose["x"]+1}},
                      {"receipt":{**self.cassette,"identity":"1:2:3"}}):
            with self.assertRaises(ValueError):
                invoke(self.reopen(), {**request, **wrong})
            self.assertEqual(self.path.read_bytes(), before)
        # A same-path replacement is never accepted as the original cassette.
        self.folder.rename(self.root / "original-folder")
        self.folder.mkdir()
        with self.assertRaises(ValueError):
            invoke(self.reopen(), request)
        self.assertEqual(self.path.read_bytes(), before)
        self.folder.rmdir()
        (self.root / "original-folder").rename(self.folder)
        # Renaming a directory may change its mtime on some filesystems;
        # establish a fresh valid saved row rather than weaken exactness.
        now = invoke(self.store,{"action":"prove-cassette","folder":str(self.folder)})["receipt"]
        if now != self.cassette:
            self.store.forget(cassette)
            cassette = self.store.save(now,self.pose,.70)
            request = {**request,"id":cassette,"receipt":now}
        self.assertEqual(invoke(self.reopen(), request),{"state":"forgotten","id":cassette})
        self.assertEqual([row["id"] for row in self.reopen().restore([self.display])],[take])
        self.assertTrue(self.folder.is_dir())
        self.assertTrue(self.take.exists())

    def test_same_path_replacements_never_rebind(self):
        old = self.take.read_bytes()
        tid = self.store.save(self.receipt, self.pose, 130)
        cid = self.store.save(self.cassette, self.pose, .70)
        self.take.rename(self.takes / "retired-original")
        self.take.write_bytes(old)
        self.take.chmod(0o600)
        self.folder.rename(self.root / "moved-folder")
        self.folder.mkdir()
        self.assertEqual(self.reopen().restore([self.display]), [
            {"id": tid, "state": "source-unavailable"}, {"id": cid, "state": "source-unavailable"}])
        with self.assertRaises(ValueError):
            self.store.save(self.receipt, self.pose, 130, tid)
        with self.assertRaises(ValueError):
            self.store.save(self.cassette, self.pose, .70, cid)

    def test_folder_swap_between_cassette_issue_and_first_save_is_refused(self):
        self.folder.rename(self.root / "original-cassette-folder")
        self.folder.mkdir()
        with self.assertRaises(ValueError):
            self.store.save(self.cassette, self.pose, .70)
        self.assertFalse(self.path.exists())

    def test_absent_display_is_not_remapped_and_reads_do_not_create(self):
        self.assertEqual(self.reopen().restore([self.display]), [])
        self.assertFalse(self.path.parent.exists())
        tid = self.store.save(self.receipt, self.pose, 130)
        for outputs in ([], [{**self.display, "screenWidth": 1024}],
                        [{**self.display, "output": "DP-2"}]):
            self.assertEqual(self.reopen().restore(outputs),
                             [{"id": tid, "state": "display-unavailable"}])
        with self.assertRaises(ValueError):
            self.store.restore([self.display, self.display])
        self.assertEqual(self.reopen().restore([self.display])[0]["state"], "ready")

    def test_bad_inputs_never_write_and_duplicate_save_does_not_clone(self):
        for pos in ({**self.pose, "x": 1919}, {**self.pose, "y": float("nan")},
                    {**self.pose, "x": -1}, {**self.pose, "extra": True}):
            with self.assertRaises(ValueError):
                self.store.save(self.receipt, pos, 130)
        with self.assertRaises(ValueError):
            self.store.save({**self.receipt, "uri": "file:///tmp/not-owned.wav"}, self.pose, 130)
        with self.assertRaises(ValueError):
            invoke(self.store, {"action": "automatic-drop", "receipt": self.receipt})
        self.assertFalse(self.path.exists())
        self.store.save(self.receipt, self.pose, 130)
        with self.assertRaises(ValueError):
            self.store.save(self.receipt, self.pose, 130)
        self.assertEqual(len(self.reopen().restore([self.display])), 1)

    def test_symlinked_media_and_corrupt_state_fail_closed(self):
        target = self.takes / "renamed.wav"
        self.take.rename(target)
        self.take.symlink_to(target)
        with self.assertRaises(ValueError):
            self.store.save(self.receipt, self.pose, 130)
        alias = self.root / "folder-alias"
        alias.symlink_to(self.folder, target_is_directory=True)
        with self.assertRaises(ValueError):
            self.store.save({**self.cassette, "folder": str(alias)}, self.pose, .70)
        self.path.parent.mkdir(mode=0o700)
        self.path.write_text('{"version":2,"records":[]}')
        self.path.chmod(0o600)
        before = self.path.read_bytes()
        with self.assertRaises(ValueError):
            self.store.save(self.cassette, self.pose, .70)
        self.assertEqual(self.path.read_bytes(), before)

    def test_atomic_failure_preserves_last_committed_state_and_private_permissions(self):
        self.store.save(self.receipt, self.pose, 130)
        before = self.path.read_bytes()
        self.assertEqual(self.path.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.path.parent.stat().st_mode & 0o777, 0o700)
        with patch("desktop_media_store.os.replace", side_effect=OSError("fixture fault")):
            with self.assertRaises(OSError):
                self.reopen().save(self.cassette, self.pose, .70)
        self.assertEqual(self.path.read_bytes(), before)
        self.assertFalse(list(self.path.parent.glob(".desktop-media-*")))

    def test_independent_writers_do_not_lose_a_record(self):
        with ThreadPoolExecutor(max_workers=2) as pool:
            one = pool.submit(self.reopen().save, self.receipt, self.pose, 130)
            two = pool.submit(self.reopen().save, self.cassette, self.pose, .70)
            ids = {one.result(), two.result()}
        self.assertEqual({row["id"] for row in self.reopen().restore([self.display])}, ids)


if __name__ == "__main__":
    unittest.main()
