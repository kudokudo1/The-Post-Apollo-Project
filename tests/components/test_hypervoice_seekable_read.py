"""Actual eSpeak synthesis and mpv null-output playback, no physical audio."""
import fcntl
import importlib.util
import os
from pathlib import Path
import shutil
import time
import unittest

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("seekable", ROOT/"scripts/hypervoice-seekable-read.py")
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


class Seekable(unittest.TestCase):
    def test_real_speech_pause_seek_stop(self):
        espeak, mpv = shutil.which("espeak-ng"), shutil.which("mpv")
        self.assertTrue(espeak and mpv, "native dependencies required")
        pcm, rate = reader.synthesize_espeak(
            "Cherry is reading a local audio passage. " * 12, espeak)
        self.assertGreater(len(pcm)/rate/2, 10)
        with reader.retained_wave(pcm, rate) as fd:
            self.assertTrue(fcntl.fcntl(fd, fcntl.F_GET_SEALS)&fcntl.F_SEAL_WRITE)
            with reader.open_player(mpv, fd, output="null") as player:
                state = player.status()
                self.assertTrue(state["paused"])
                self.assertAlmostEqual(state["duration"], len(pcm)/rate/2, delta=0.2)
                player.apply("PLAY")
                time.sleep(0.5)
                state = player.apply("PAUSE")
                self.assertTrue(state["paused"])
                self.assertGreater(state["position"], 0)
                time.sleep(0.3)
                self.assertAlmostEqual(player.status()["position"], state["position"], delta=0.15)
                for target in (8, 2, 12):
                    player.apply("SEEK", target)
                    deadline = time.monotonic()+3
                    while abs(player.status()["position"]-target)>0.25 and time.monotonic()<deadline:
                        time.sleep(0.03)
                    self.assertAlmostEqual(player.status()["position"], target, delta=0.25)
                    self.assertTrue(player.status()["paused"])
                player.apply("PLAY")
                time.sleep(0.3)
                self.assertGreater(player.status()["position"], 12)
            self.assertEqual(player.channel.fileno(), -1)
        with self.assertRaises(OSError):
            os.fstat(fd)

    def test_invalid_input_and_audio(self):
        for value in ("", " ", "x"*4097, "x\0y"):
            with self.assertRaises(ValueError):
                reader.checked_text(value)
        with self.assertRaises(ValueError):
            with reader.retained_wave(b"x", 22050):
                pass

if __name__=="__main__":
    unittest.main()
