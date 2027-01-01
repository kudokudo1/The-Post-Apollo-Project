import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

MEDIA = Path(__file__).resolve().parents[2] / "scripts/media"
sys.path.insert(0, str(MEDIA))
import credenza_disc_source as disc


def listing(path):
    st = path.stat()
    return st.st_dev, st.st_ino, st.st_size, st.st_mtime_ns


class ShelfDiscSource(unittest.TestCase):
    def test_all_extensions_are_passive_including_nonmedia_and_no_extension(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            names = ("one.MP3", "two.flac", "three.wav", "live.ogg", "live.oga",
                     "four.mp4", "five.m4v", "six.mkv", "seven.m2ts", "eight.aac",
                     "nine.m4a", "ten.opus", "MiniDisc.aea", "plain", "zero.dat",
                     "named # % root.txt", "document.pdf", "photo.png", ".profile")
            # Not actually decodable. The file leaves Shelf unchanged and
            # granting a format-specific seat would be a separate transaction.
            for name in names:
                with self.subTest(name=name):
                    p = root / name
                    data = b"" if name == "zero.dat" else b"literal non-media test bytes"
                    p.write_bytes(data)
                    expected = listing(p)
                    receipt = disc.inspect_file(str(p), str(root), expected)
                    self.assertEqual(receipt["kind"], "shelf-file")
                    self.assertEqual(receipt["name"], p.name)
                    self.assertEqual(receipt["extension"], p.suffix[1:])
                    self.assertEqual(receipt["uri"], p.as_uri())
                    self.assertEqual(receipt["bytes"], len(data))
                    self.assertEqual(disc.inspect_file(str(p), str(root), receipt["identity"]), receipt)
                    self.assertEqual(listing(p), expected)
                    self.assertFalse({"artwork", "reader", "codec", "leaseUri", "playable"} & receipt.keys())
            program = root / "example"
            program.write_bytes(b"#!/bin/false\n")
            program.chmod(0o755)
            receipt = disc.inspect_file(str(program), str(root), listing(program))
            self.assertEqual(receipt["kind"], "shelf-file")
            self.assertEqual(receipt["extension"], "")

    def test_symlinks_special_files_and_changed_original_fail_closed(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            box = root / "box"
            box.mkdir()
            actual = box / "clip.mp4"
            actual.write_bytes(b"opaque")
            old = listing(actual)
            alias = box / "alias.mp4"
            alias.symlink_to(actual)
            bridge = root / "bridge"
            bridge.symlink_to(box, target_is_directory=True)
            pipe = box / "fifo"
            os.mkfifo(pipe)
            directory = box / "folder"
            directory.mkdir()
            for obj, folder in [(alias, box), (bridge / actual.name, bridge), (pipe, box),
                                (directory, box), (actual, root)]:
                with self.subTest(obj=obj), self.assertRaises((ValueError, OSError)):
                    disc.inspect_file(str(obj), str(folder), old)
            receipt = disc.inspect_file(str(actual), str(box), old)
            actual.rename(box / "previous.mp4")
            actual.write_bytes(b"opaque")
            with self.assertRaises(ValueError):
                disc.inspect_file(str(actual), str(box), receipt["identity"])
            with self.assertRaises(ValueError):
                disc.inspect_file(str(actual), str(box), old)

    def test_directory_swap_after_open_does_not_issue(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            box = root / "box"; box.mkdir()
            file = box / "file"
            file.write_bytes(b"content")
            old = listing(file)
            open_absolute = disc.open_absolute
            calls = 0

            def swap(stack, folder, directory=False):
                nonlocal calls
                calls += 1
                if calls == 2:
                    previous = root / "previous"
                    folder.rename(previous)
                    folder.mkdir()
                    os.link(previous / file.name, file)
                return open_absolute(stack, folder, directory=directory)

            with patch.object(disc, "open_absolute", swap), self.assertRaisesRegex(ValueError, "folder identity"):
                disc.inspect_file(str(file), str(box), old)

    def test_cli_receipt_and_no_decoder_or_file_content(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            file = root / "exact.unknown"
            file.write_bytes(b"x")
            dev, ino, size, mtime = listing(file)
            whole, frac = divmod(mtime, 1_000_000_000)
            tuple_args = [str(dev), str(ino), str(size), f"{whole}.{frac:09d}"]
            cmd = ["/usr/bin/python3", "-B", str(MEDIA / "credenza_disc_source.py")]
            checked = subprocess.run([*cmd, "disc", str(file), str(root), *tuple_args],
                                     check=True, capture_output=True, text=True)
            receipt = json.loads(checked.stdout)
            recheck = subprocess.run([*cmd, "disc-recheck", str(file), str(root), receipt["identity"]],
                                     check=True, capture_output=True, text=True)
            self.assertEqual(json.loads(recheck.stdout), receipt)
            rejected = subprocess.run([*cmd, "disc", str(file), str(root), *tuple_args[:-1], "NaN"],
                                      capture_output=True, text=True)
            self.assertEqual(rejected.returncode, 65)
            self.assertEqual(rejected.stdout, "")
            with patch("os.read", side_effect=AssertionError("must not read file content")), \
                 patch("subprocess.run", side_effect=AssertionError("must not probe or launch")):
                self.assertEqual(disc.inspect_file(str(file), str(root), listing(file)), receipt)


if __name__ == "__main__":
    unittest.main()
