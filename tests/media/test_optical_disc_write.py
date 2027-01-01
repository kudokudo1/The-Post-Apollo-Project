#!/usr/bin/env python3
"""PX-9 backend proof: synthetic data only, no device, recorder or playback."""
from dataclasses import replace
import hashlib
import os
from pathlib import Path
import sys
import tempfile
import unittest
import wave

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'scripts/media'))
from optical_disc_write import Blank, Selection, write_selected, reopen_written
from credenza_media_source import fingerprint


class OpticalWriteTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base = Path(self.temp.name)
        self.dest = self.base / 'optical'
        self.dest.mkdir(mode=0o700)
        self.source = self.base / 'selected.wav'
        with wave.open(str(self.source), 'wb') as file:
            file.setparams((2, 2, 48000, 0, 'NONE', 'not compressed'))
            file.writeframes(bytes(48000 * 4))
        self.blank = Blank('a' * 32)
        self.selected = Selection(str(self.source), str(self.base), fingerprint(self.source.stat()))

    def write(self, selection=None, blank=None, current=None):
        return write_selected(self.dest, selection or self.selected, blank or self.blank,
                              current or (lambda: self.blank))

    def no_partial(self):
        self.assertFalse(list(self.dest.glob('.partial-*')))

    def test_copy_reopen_and_duplicate_refused(self):
        initial = self.source.read_bytes()
        receipt = self.write()
        self.assertEqual(receipt.sha256, hashlib.sha256(initial).hexdigest())
        self.assertEqual(receipt.kind, 'px9-data-cdr-written')
        self.assertEqual(receipt.source_identity, self.selected.identity)
        self.assertEqual(fingerprint(self.source.stat()), self.selected.identity)
        backing = self.dest / (self.blank.instance + '.data-cdr.wav')
        self.assertEqual(backing.read_bytes(), initial)
        self.assertNotEqual(self.source.stat().st_ino, backing.stat().st_ino)
        self.assertEqual(backing.stat().st_mode & 0o777, 0o600)
        self.assertEqual(backing.stat().st_nlink, 1)
        fd = reopen_written(self.dest, receipt)
        with os.fdopen(fd, 'rb') as reader:
            self.assertEqual(reader.read(), initial)
        with self.assertRaises(FileExistsError):
            self.write()
        self.assertEqual(backing.read_bytes(), initial)
        self.no_partial()
        with self.assertRaises(ValueError):
            reopen_written(self.dest, replace(receipt, sha256='0' * 64))
        with backing.open('ab') as dest:
            dest.write(b'change')
        with self.assertRaises(ValueError):
            reopen_written(self.dest, receipt)

    def test_wrong_blank_stale_selection_or_eject(self):
        for blank in (Blank('a'*32, 'stock:mini-cdr'), Blank('../wrong')):
            with self.assertRaises(ValueError):
                self.write(blank=blank)
        with self.assertRaises(ValueError):
            self.write(selection=replace(self.selected, identity='1:2:3:4:5'))
        calls = 0
        def seat():
            nonlocal calls
            calls += 1
            return self.blank if calls < 3 else None
        with self.assertRaises(ValueError):
            self.write(current=seat)
        self.assertEqual(list(self.dest.iterdir()), [])
        self.assertEqual(fingerprint(self.source.stat()), self.selected.identity)

    def test_non_pcm_truncated_and_symlink_refused(self):
        bad = self.base / 'bad.wav'
        with wave.open(str(bad), 'wb') as file:
            file.setparams((1, 2, 44100, 0, 'NONE', 'not compressed'))
            file.writeframes(bytes(100))
        with self.assertRaises(ValueError):
            self.write(selection=Selection(str(bad), str(self.base), fingerprint(bad.stat())))
        bad.write_bytes(self.source.read_bytes()[:-10])
        with self.assertRaises(ValueError):
            self.write(selection=Selection(str(bad), str(self.base), fingerprint(bad.stat())))
        bad.unlink()
        bad.symlink_to(self.source)
        with self.assertRaises(OSError):
            self.write(selection=Selection(str(bad), str(self.base), self.selected.identity))
        self.assertEqual(list(self.dest.iterdir()), [])

    def test_mutation_during_staging(self):
        calls = 0
        def seat():
            nonlocal calls
            calls += 1
            if calls == 2:
                with self.source.open('ab') as f:
                    f.write(b'x')
            return self.blank
        with self.assertRaises(ValueError):
            self.write(current=seat)
        self.assertEqual(list(self.dest.iterdir()), [])


if __name__ == '__main__':
    unittest.main()
