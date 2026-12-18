"""Offline Kokoro adapter tests: no model, voice pack, network or audio device."""
import importlib.util
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "scripts/hypervoice-kokoro-read.py"
spec = importlib.util.spec_from_file_location("kokoro_adapter", HELPER)
adapter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(adapter)

try:
    import numpy
except ImportError:
    numpy = None


class FakeEngine:
    def __init__(self):
        self.calls = []

    def create(self, text, voice, speed, lang):
        self.calls.append((text, voice, lang))
        return numpy.array([0.0, 0.5, -2.0], dtype=numpy.float32), 24000


class KokoroReadTest(unittest.TestCase):
    def test_missing_installation_refuses_silently(self):
        with tempfile.TemporaryDirectory() as home:
            for mode in (["--session"], ["--synthesis"]):
                result = subprocess.run([sys.executable, str(HELPER), *mode],
                    input=b"private phrase", capture_output=True,
                    env={**os.environ, "HOME": home}, timeout=10)
                self.assertEqual(result.returncode, adapter.UNAVAILABLE, mode)
                self.assertEqual(result.stdout + result.stderr, b"", mode)

    def test_voice_choice_is_validated(self):
        with tempfile.TemporaryDirectory() as directory:
            voice = Path(directory) / "voice"
            with patch.object(adapter, "VOICE_FILE", voice):
                self.assertEqual(adapter.chosen_voice(), adapter.DEFAULT_VOICE)
                voice.write_text("af_bella\n")
                self.assertEqual(adapter.chosen_voice(), "af_bella")
                voice.write_text("../../etc/passwd")
                self.assertEqual(adapter.chosen_voice(), adapter.DEFAULT_VOICE)

    @unittest.skipUnless(numpy, "numpy required")
    def test_pcm16_clips_float_audio(self):
        pcm = adapter.pcm16(numpy.array([0.0, 1.0, -1.5], dtype=numpy.float32))
        self.assertEqual(pcm, (0).to_bytes(2, "little", signed=True)
            + (32767).to_bytes(2, "little", signed=True)
            + (-32767).to_bytes(2, "little", signed=True))

    @unittest.skipUnless(numpy, "numpy required")
    def test_segments_play_in_order_through_shared_custody(self):
        engine, played = FakeEngine(), []
        text = "word " * 150
        with patch.object(adapter.adapter, "play_chunk",
                          lambda chunk, player: played.append(chunk)):
            self.assertEqual(adapter.speak_text(text, engine, "af_heart", "player"), 0)
        self.assertEqual("".join(c[0] for c in engine.calls), text)
        self.assertTrue(all(c[1:] == ("af_heart", "en-us") for c in engine.calls))
        self.assertEqual(len(played), len(engine.calls))
        self.assertTrue(all(c.sample_rate == 24000 and c.sample_width == 2
                            and c.sample_channels == 1 for c in played))


if __name__ == "__main__":
    unittest.main()
