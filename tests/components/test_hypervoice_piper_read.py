"""Offline adapter tests: no voice assets, microphone, or real audio device."""
import importlib.util
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time
from types import SimpleNamespace
import unittest

ROOT = Path(__file__).resolve().parents[2]
HELPER = ROOT / "scripts/hypervoice-piper-read.py"
spec = importlib.util.spec_from_file_location("adapter", HELPER)
adapter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(adapter)

class PiperReadTest(unittest.TestCase):
    def test_bounded_segments(self):
        value = "hello " * 400 + "end"
        parts = list(adapter.segments(value))
        self.assertEqual("".join(parts), value)
        self.assertTrue(all(len(p) <= 500 for p in parts))

    def test_missing_installation_refuses(self):
        with tempfile.TemporaryDirectory() as home:
            result = subprocess.run([sys.executable, str(HELPER)],
                input=b"private phrase", capture_output=True,
                env={**os.environ, "HOME": home}, timeout=5)
        self.assertEqual(result.returncode, adapter.UNAVAILABLE)
        self.assertEqual(result.stdout + result.stderr, b"")

    def player(self, directory, code):
        path = Path(directory) / "player"
        path.write_text("#!" + sys.executable + "\n" + code)
        path.chmod(0o700)
        return str(path)

    def test_memfd_wave_playback_transport(self):
        with tempfile.TemporaryDirectory() as directory:
            player = self.player(directory, """
import sys, wave
with wave.open(sys.argv[1], "rb") as f:
    assert f.getnchannels() == 1
    assert f.getsampwidth() == 2
    assert f.getframerate() == 22050
    assert f.readframes(3) == bytes([1, 0, 2, 0, 3, 0])
""")
            chunk = SimpleNamespace(audio_int16_bytes=bytes([1,0,2,0,3,0]),
                sample_channels=1, sample_width=2, sample_rate=22050)
            adapter.play_chunk(chunk, player)
            self.assertEqual(sorted(os.listdir(directory)), ["player"])

    def test_stop_reaps_playback(self):
        with tempfile.TemporaryDirectory() as directory:
            marker = Path(directory) / "pid"
            player = self.player(directory, """
import os, pathlib, time
pathlib.Path(os.environ["HV_TEST_PID"]).write_text(str(os.getpid()))
time.sleep(60)
""")
            source = """
import importlib.util, signal, sys
from types import SimpleNamespace
spec = importlib.util.spec_from_file_location("adapter", sys.argv[1])
a = importlib.util.module_from_spec(spec)
spec.loader.exec_module(a)
signal.signal(signal.SIGTERM, a.stop_handler)
a.play_chunk(SimpleNamespace(audio_int16_bytes=b'\\x01\\x00',
    sample_channels=1, sample_width=2, sample_rate=22050), sys.argv[2])
"""
            owner = subprocess.Popen([sys.executable, "-c", source, str(HELPER), player],
                env={**os.environ, "HV_TEST_PID": str(marker)})
            pid = None
            try:
                deadline = time.monotonic() + 5
                while not marker.exists() and time.monotonic() < deadline:
                    time.sleep(.02)
                self.assertTrue(marker.exists())
                pid = int(marker.read_text())
                owner.terminate()
                self.assertEqual(owner.wait(timeout=3), 143)
                with self.assertRaises(ProcessLookupError):
                    os.kill(pid, 0)
            finally:
                if owner.poll() is None:
                    owner.kill()
                    owner.wait()
                if pid is not None:
                    try:
                        os.kill(pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass

    def test_existing_reader_contract(self):
        service = (ROOT / "services/speech/HyperVoiceService.qml").read_text()
        ui = (ROOT / "modules/HyperVoice.qml").read_text()
        self.assertIn('selectedEngine: "espeak"', service)
        self.assertIn('exec espeak-ng --stdin', service)
        self.assertIn('write(root.pendingText)', service)
        self.assertIn('engine.signal(15)', service)
        self.assertIn('Only onExited confirms child retirement', service)
        self.assertIn('onLeftClicked: speech.toggleEngine()', ui)
        self.assertIn('onLeftClicked: speech.speak(editor.text)', ui)
        self.assertIn('onLeftClicked: speech.stop()', ui)

if __name__ == "__main__":
    unittest.main()
