import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SRC = Path(__file__).resolve().parents[2] / "scripts/media"
sys.path.insert(0, str(SRC))
from hifi_minidisc_source import main, verify


class TestMiniDiscSource(unittest.TestCase):
    def test_exact_owned_audio_fingerprint_and_no_writes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            for suffix in ("m4a", "aac"):
                source = root / f"selected.{suffix}"
                subprocess.run(["/usr/bin/ffmpeg", "-v", "error", "-f", "lavfi",
                                "-i", "sine=frequency=520:duration=0.25", "-c:a", "aac",
                                str(source)], check=True)
                content = source.read_bytes()
                receipt = verify(str(source))
                self.assertEqual(receipt["kind"], "minidisc-aac")
                self.assertEqual(receipt, verify(str(source), receipt["identity"]))
                self.assertEqual(content, source.read_bytes())
                branch = root / f"shortcut.{suffix}"
                branch.symlink_to(source)
                self.assertEqual(main(["--verify", str(branch), receipt["identity"]]), 65)
                stale = root / f"stale.{suffix}"
                stale.write_bytes(content)
                os.replace(stale, source)
                self.assertEqual(main(["--verify", str(source), receipt["identity"]]), 65)

    def test_playback_holds_exact_instance_across_path_replacement(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "audio.m4a"
            subprocess.run(["/usr/bin/ffmpeg", "-v", "error", "-f", "lavfi",
                            "-i", "sine=frequency=520:duration=0.25", "-c:a", "aac",
                            str(source)], check=True)
            original = source.read_bytes()
            proof = verify(str(source))
            with subprocess.Popen(
                [sys.executable, "-B", str(SRC/"hifi_minidisc_source.py"), "--play-lease",
                 str(source), proof["identity"]],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
            ) as process:
                try:
                    wire = json.loads(process.stdout.readline())
                    leased = Path(wire["leaseUri"].removeprefix("file://"))
                    source.rename(root/"replaced.m4a")
                    source.write_bytes(b"new unrelated file")
                    self.assertEqual(leased.read_bytes(), original)
                finally:
                    process.stdin.close()
                    self.assertEqual(process.wait(timeout=5), 0)
            self.assertFalse(leased.exists())

    def test_renamed_wav_and_audio_plus_video_reject(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            corrupt = root / "bogus.aac"
            corrupt.write_bytes(b"not a recognized stream " * 5)
            video = root / "video.m4a"
            subprocess.run(["/usr/bin/ffmpeg", "-v", "error", "-f", "lavfi",
                            "-i", "color=c=black:size=16x16:duration=0.3",
                            "-f", "lavfi", "-i", "sine=frequency=440:duration=0.3",
                            "-c:a", "aac", "-c:v", "mpeg4", "-f", "mp4", str(video)], check=True)
            for candidate in (video, corrupt):
                with self.assertRaises((ValueError, subprocess.CalledProcessError)):
                    verify(str(candidate))


if __name__ == "__main__":
    unittest.main()
