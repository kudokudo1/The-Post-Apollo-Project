"""Actual eSpeak synthesis and mpv null-output playback, no physical audio."""
import fcntl
import importlib.util
import os
from pathlib import Path
import shutil
import time
import unittest
from types import SimpleNamespace
from unittest.mock import patch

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

    def test_natural_end_and_clean_retry(self):
        pcm, rate = reader.synthesize_espeak("Hello Cherry.", shutil.which("espeak-ng"))
        with reader.retained_wave(pcm, rate) as fd:
            with reader.open_player(shutil.which("mpv"), fd, output="null") as player:
                player.apply("PLAY")
                deadline = time.monotonic()+10
                while time.monotonic()<deadline:
                    state=player.status()
                    if state["eof"]:
                        break
                    time.sleep(0.05)
                self.assertTrue(state["eof"])
                self.assertAlmostEqual(state["position"],state["duration"])
        self.assertFalse(reader.ORIGINAL_CHILDREN)
        def fail():
            raise reader.PlayerError("test failure after cleanup")
        self.assertEqual(reader.exit_with_custody(fail),71)
        with patch.object(reader,"ORIGINAL_CHILDREN",{object()}):
            self.assertEqual(reader.exit_with_custody(fail),70)
        with reader.retained_wave(pcm,rate) as fd:
            with reader.open_player(shutil.which("mpv"),fd,output="null") as player:
                self.assertTrue(player.status()["paused"])
        self.assertFalse(reader.ORIGINAL_CHILDREN)

    def test_piper_segments_share_one_exact_timeline(self):
        chunks = [SimpleNamespace(audio_int16_bytes=b"\x01\x00\x02\x00",
                    sample_rate=22050, sample_channels=1, sample_width=2),
                  SimpleNamespace(audio_int16_bytes=b"\x03\x00",
                    sample_rate=22050, sample_channels=1, sample_width=2)]
        calls = []
        def synthesize(part, syn_config):
            calls.append((part, syn_config))
            return iter([chunks[len(calls)-1]])
        voice = SimpleNamespace(synthesize=synthesize)
        config = object()
        pcm, rate = reader.collect_piper_pcm("first second", voice, config,
                                              lambda _: ["first ", "second"])
        self.assertEqual(bytes(pcm), b"\x01\x00\x02\x00\x03\x00")
        self.assertEqual(rate, 22050)
        self.assertEqual(calls, [("first ", config), ("second", config)])
        chunks[1].sample_rate = 16000
        calls.clear()
        with self.assertRaises(ValueError):
            reader.collect_piper_pcm("first second", voice, config,
                                     lambda _: ["first ", "second"])
        chunks[1].sample_rate = 22050
        calls.clear()
        with patch.object(reader, "MAX_PCM", 4), self.assertRaises(ValueError):
            reader.collect_piper_pcm("first second", voice, config,
                                     lambda _: ["first ", "second"])

    def test_piper_missing_local_installation_refuses(self):
        from tempfile import TemporaryDirectory
        with TemporaryDirectory() as home, patch.object(reader.Path, "home",
                                                         return_value=Path(home)):
            with self.assertRaises(reader.Unavailable):
                reader.synthesize_piper("local phrase")

    def test_invalid_input_and_audio(self):
        for value in ("", " ", "x"*4097, "x\0y"):
            with self.assertRaises(ValueError):
                reader.checked_text(value)
        with self.assertRaises(ValueError):
            with reader.retained_wave(b"x", 22050):
                pass

if __name__=="__main__":
    unittest.main()
