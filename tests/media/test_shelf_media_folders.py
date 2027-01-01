"""Synthetic immediate listings and exact nested Shelf DVD receipts."""
from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile
import unittest

SCRIPTS = Path(__file__).resolve().parents[2] / "scripts/media"
sys.path.insert(0, str(SCRIPTS))
from credenza_media_browse import browse


class ShelfMediaFolders(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.nested = self.home / "Music/Recordings/Session"
        self.nested.mkdir(parents=True)
        self.videos = self.home / "Videos/Edits"
        self.videos.mkdir(parents=True)
        self.foreign = self.home / "Private"
        self.foreign.mkdir()
        (self.foreign / "Outside.wav").write_bytes(b"not inspected")
        (self.nested / "clip.wav").write_bytes(b"synthetic WAV display bytes")
        (self.nested / "track.mp3").write_bytes(b"synthetic MP3 display bytes")
        (self.nested / "Next").mkdir()
        (self.nested / "Next/deep.wav").write_bytes(b"not read from parent")
        (self.nested / "Alias").symlink_to(self.foreign)
        self.dvd = self.videos / "Edit.mp4"
        self.dvd.write_bytes(b"\0\0\0\x18ftypmp42" + b"\0"*16)  # container receipt only, not playback

    def selected(self, file, directory):
        rows = list(browse(str(directory), str(self.home)))
        parent = rows[0]
        row = next(row for row in rows[1:] if row[2]==str(file))
        return self.dvd_args(row, parent)

    @staticmethod
    def dvd_args(row, parent):
        return ["--inspect-shelf-exact", row[2], parent[2], row[3], row[5], row[6], row[7], parent[6], parent[7]]

    def run_dvd(self, args):
        return subprocess.run([sys.executable, "-B", str(SCRIPTS/"hifi_choose_video.py"), *args],
                              env={**os.environ, "HOME":str(self.home)}, capture_output=True, text=True, timeout=5)

    def test_first_level_and_nested_rows_only(self):
        rows = list(browse(str(self.nested), str(self.home)))
        self.assertEqual(rows[0][:3], ("P", "", str(self.nested)))
        self.assertEqual({row[1]:row[0] for row in rows[1:]},
                         {"Next":"d", "Alias":"l", "clip.wav":"f", "track.mp3":"f"})
        self.assertEqual([row[1] for row in list(browse(str(self.nested/"Next"), str(self.home)))[1:]], ["deep.wav"])
        self.assertEqual(len(list(browse(str(self.home/"Music"), str(self.home)))), 2)

    def test_rejects_scope_escape_symlinks_and_replacement(self):
        with self.assertRaises(ValueError):
            list(browse(str(self.foreign), str(self.home)))
        with self.assertRaises(OSError):
            list(browse(str(self.nested/"Alias"), str(self.home)))
        with self.assertRaises(ValueError):
            list(browse(str(self.nested/".."/".."/".."/"Private"), str(self.home)))
        approved = list(browse(str(self.foreign), str(self.home), str(self.foreign)))
        self.assertEqual(approved[1][1], "Outside.wav")
        current = self.nested.parent
        current.rename(current.with_name("Old"))
        current.symlink_to(self.foreign)
        with self.assertRaises(OSError):
            list(browse(str(self.nested), str(self.home)))

    def test_nested_dvd_exact_directory_and_file_lease(self):
        args = self.selected(self.dvd, self.videos)
        result = self.run_dvd(args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)["uri"], self.dvd.as_uri())
        previous = self.dvd.stat()
        staged = self.videos/"New.mp4"
        staged.write_bytes(self.dvd.read_bytes())
        os.utime(staged, ns=(previous.st_atime_ns,previous.st_mtime_ns))
        self.dvd.unlink()
        staged.rename(self.dvd)
        self.assertNotEqual(self.run_dvd(args).returncode, 0)
        args = self.selected(self.dvd,self.videos)
        old = self.videos.with_name("Old")
        self.videos.rename(old)
        self.videos.mkdir()
        os.link(old/self.dvd.name,self.dvd)
        self.assertNotEqual(self.run_dvd(args).returncode, 0)
        self.dvd.unlink()
        self.videos.rmdir()
        self.videos.symlink_to(old)
        self.assertNotEqual(self.run_dvd(args).returncode, 0)


if __name__ == "__main__":
    unittest.main()
