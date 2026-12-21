import math
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch
import wave

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
import px7_visualizer_report as report


class VisualizerTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.takes = Path(self.tmp.name)
        self.take = self.takes / "Hi-Fi Take 2026-12-21 100000 9876abcd.wav"

    def make(self, count, freq=750, rate=16000, anti_phase=True):
        with wave.open(str(self.take), "wb") as audio:
            audio.setparams((2, 2, rate, 0, "NONE", "not compressed"))
            for i in range(count):
                value = int(16384 * math.sin(2 * math.pi * freq * i / rate))
                audio.writeframesraw(struct.pack("<hh",value,-value if anti_phase else value))
        self.take.chmod(0o600)
        return report.take_identity(self.take.stat())

    def inspect(self, identity):
        return report.inspect(self.takes,self.take.as_uri(),identity)

    def test_actual_frequency_and_antiphase_stereo(self):
        identity = self.make(16384)
        before = self.take.read_bytes()
        reply = self.inspect(identity)
        strongest = max(reply["bands"],key=lambda b:b["dbfs"])
        self.assertAlmostEqual(strongest["dbfs"],-6.02,places=1)
        self.assertLessEqual(strongest["lowHz"],750)
        self.assertGreater(strongest["highHz"],750)
        self.assertEqual(len(reply["peaks"]),96)
        self.assertEqual(self.take.read_bytes(),before)
        self.assertEqual(list(self.takes.iterdir()),[self.take])

    def test_short_take_uses_waveform_and_real_amplitudes(self):
        reply = self.inspect(self.make(48))
        self.assertEqual(reply["bands"],[])
        self.assertEqual(len(reply["peaks"]),48)
        self.assertTrue(any(lo < -10000 and hi > 10000 for lo,hi in reply["peaks"]))

    def test_stale_selection_replacement_and_unsafe_input(self):
        identity = self.make(900)
        self.make(901)
        with self.assertRaises(ValueError):
            self.inspect(identity)
        with self.assertRaises(ValueError):
            report.inspect(self.takes,"file:///etc/passwd",identity)
        self.take.chmod(0o644)
        with self.assertRaises(ValueError):
            self.inspect(report.take_identity(self.take.stat()))

    def test_symlink_and_byte_budget_fail_closed(self):
        identity = self.make(900)
        with patch.object(report,"MAX_BYTES",128):
            with self.assertRaises(ValueError):
                self.inspect(identity)
        moved = self.take.with_suffix(".old")
        self.take.rename(moved)
        self.take.symlink_to(moved)
        with self.assertRaises(OSError):
            self.inspect(identity)

if __name__ == "__main__":
    unittest.main()
