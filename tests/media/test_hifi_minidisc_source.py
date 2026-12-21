import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

SRC = Path(__file__).resolve().parents[2] / "scripts/media"
sys.path.insert(0, str(SRC))
from hifi_minidisc_source import main, verify


class TestMiniDiscSource(unittest.TestCase):
    def test_renamed_aac_and_non_aea_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            aac = root / "different-format.m4a"
            subprocess.run(["/usr/bin/ffmpeg", "-v", "error", "-f", "lavfi",
                            "-i", "sine=frequency=520:duration=0.25", "-c:a", "aac",
                            str(aac)], check=True)
            spoof = root / "renamed.aea"
            shutil.copyfile(aac, spoof)
            self.assertEqual(main(["--verify", str(aac), "fake"]), 65)
            with self.assertRaises((ValueError, subprocess.CalledProcessError)):
                verify(str(spoof))

    @unittest.skipUnless(os.environ.get("PA_SYNTHETIC_AEA_FIXTURE"), "requires verified synthetic ATRAC1 fixture")
    def test_authentic_source_and_permanent_descriptor_ownership(self):
        fixture = Path(os.environ["PA_SYNTHETIC_AEA_FIXTURE"])
        original = fixture.read_bytes()
        self.assertEqual(hashlib.sha256(original).hexdigest(),
                         "ab28db423babdd5504e04b349cf19a06dd9b3fd952d5d33757248644f5994d40")
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "audio.aea"
            source.write_bytes(original)
            proof = verify(str(source))
            self.assertEqual(proof["kind"], "minidisc-atrac1")
            self.assertEqual(proof["codec"], "atrac1")
            self.assertEqual(verify(str(source), proof["identity"]), proof)
            branch = root / "shortcut.aea"
            branch.symlink_to(source)
            with self.assertRaises(ValueError):
                verify(str(branch))
            with subprocess.Popen(
                [sys.executable, "-B", str(SRC/"hifi_minidisc_source.py"), "--play-lease",
                 str(source), proof["identity"]],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
            ) as process:
                try:
                    wire = json.loads(process.stdout.readline())
                    leased = Path(wire["leaseUri"].removeprefix("file://"))
                    source.rename(root/"previous.aea")
                    source.write_bytes(b"new unrelated file")
                    self.assertEqual(leased.read_bytes(), original)
                    self.assertEqual(main(["--verify", str(source), proof["identity"]]), 65)
                finally:
                    process.stdin.close()
                    self.assertEqual(process.wait(timeout=5), 0)
            self.assertFalse(leased.exists())


if __name__ == "__main__":
    unittest.main()
