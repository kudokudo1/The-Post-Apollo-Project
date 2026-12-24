"""Numeric PCM transformation only; no generated playable audio or device I/O."""
import ast
from pathlib import Path
import struct
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/audio"))
from patch_channel_mode import apply_mode

class MonoRecord(unittest.TestCase):
    def test_numeric_frames(self):
        data = struct.pack("<hhhhhhhh", 6, 2, -6, 2, 32767, -32767, -32768, -32768)
        self.assertEqual(apply_mode(data, "mono"), struct.pack("<hhhhhhhh", 4, 4, -2, -2, 0, 0, -32768, -32768))
        self.assertIs(apply_mode(data, "stereo"), data)
        with self.assertRaises(ValueError):
            apply_mode(data[:-1], "mono")

    def test_real_writer_order_and_permission(self):
        source = (ROOT / "scripts/audio/hifi_record_take.py").read_text()
        ast.parse(source)
        self.assertIn('if args.channel_mode != "stereo" and not args.record_patch:', source)
        with self.subTest("serial cannot claim mono"):
            proc = subprocess.run([sys.executable, "-B", str(ROOT / "scripts/audio/hifi_record_take.py"),
                                   "--serial", "1", "--directory", "/nonexistent", "--channel-mode", "mono"],
                                  capture_output=True, text=True)
            self.assertEqual(proc.returncode, 2, proc.stderr)
            self.assertIn("MONO requires an exact patch source", proc.stderr)
        folded = source.index("pcm = apply_mode(chunks[:used], args.channel_mode)")
        self.assertLess(folded, source.index("take.writeframesraw(pcm)", folded))
        self.assertLess(folded, source.index("stereo_peaks(pcm)", folded))
        qml = (ROOT / "widgets/MediaDeckTakeCapture.qml").read_text()
        self.assertIn('onPatchTicketChanged: if (busy && captureKind === "patch" && patchTicket !== capturedPatch) interruptCapture()', qml)
        self.assertIn('"--channel-mode", JSON.parse(capturedPatch)[3] ?? "stereo"', qml)

if __name__ == "__main__":
    unittest.main()
