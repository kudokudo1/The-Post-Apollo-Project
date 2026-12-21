from pathlib import Path
import json
import os
import subprocess
import sys
import tempfile
import unittest
import wave

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts/audio"))
from hifi_record_take import take_identity


class Px7CassettePlaylist(unittest.TestCase):
    def test_cli_exact_receipt_no_copies_and_missing_stays_listed(self):
        with tempfile.TemporaryDirectory() as working:
            base = Path(working)
            data, tape, tape_b = base / "data", base / "tape", base / "second"
            takes = data / "hi-fi-takes"
            takes.mkdir(mode=0o700, parents=True)
            tape.mkdir()
            tape_b.mkdir()
            src = takes / "PX-7 Memo 2026-12-21 120000 abcdef12.wav"
            with wave.open(str(src), "wb") as wav:
                wav.setparams((2, 2, 48000, 4, "NONE", "not compressed"))
                wav.writeframes(b"\0" * 16)
            src.chmod(0o600)
            proof = take_identity(src.stat())
            original = src.read_bytes()

            def cli(folder=tape, receipt=None):
                command = [
                    sys.executable, "-B", str(ROOT / "scripts/media/px7_cassette_playlist.py"),
                    "--data", str(data), "--folder", str(folder),
                ]
                if receipt is not None:
                    command += ["--take", receipt[0], "--identity", receipt[1]]
                return json.loads(subprocess.check_output(command, text=True))

            self.assertEqual(cli()["entries"], [])
            self.assertFalse((data / "px7-cassette-playlists").exists())
            self.assertEqual(cli(receipt=(src.as_uri(), "1:2:3:4:5"))["state"], "disc-unverified")
            self.assertEqual(cli(receipt=((base / src.name).as_uri(), proof))["state"], "disc-unverified")
            self.assertEqual(cli(receipt=(src.as_uri(), proof)),
                             {"state": "added", "entries": [{"label": src.stem, "available": True}]})
            self.assertEqual(cli(receipt=(src.as_uri(), proof))["state"], "already-listed")
            self.assertEqual(cli(folder=tape_b)["entries"], [])
            self.assertEqual(src.read_bytes(), original)
            self.assertEqual(take_identity(src.stat()), proof)
            self.assertEqual(list(tape.iterdir()), [])
            self.assertEqual(list(tape_b.iterdir()), [])
            src.unlink()
            self.assertEqual(cli()["entries"], [{"label": src.stem, "available": False}])
            # Replacing the name with a different WAV cannot bless a stale receipt.
            src.write_bytes(original)
            src.chmod(0o600)
            self.assertEqual(cli()["entries"], [{"label": src.stem, "available": False}])
            self.assertEqual(cli(receipt=(src.as_uri(), proof))["state"], "disc-unverified")


if __name__ == "__main__":
    unittest.main()
