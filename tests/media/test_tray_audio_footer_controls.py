"""In-memory tests: never inspect or run a real PipeWire graph."""
from pathlib import Path
from types import SimpleNamespace
from unittest import TestCase, mock
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
from tray_audio_route import TrayRoute


class TrayControls(TestCase):
    def setUp(self):
        self.route = TrayRoute(SimpleNamespace(env={}), True, "px6:main-mix-out", "f" * 32, "8", 23)

    def test_mute_preserves_gain_and_targets_the_verified_stream_only(self):
        with mock.patch.object(self.route, "verified", return_value=58), mock.patch("tray_audio_route.subprocess.run") as cmd:
            for requested, expected in ((b'{"mute":true}', "1"), (b'{"mute":false}', "0")):
                event = self.route.change_control(requested)
                self.assertEqual(event, {"state": "mute", "muted": expected == "1"})
                self.assertEqual(cmd.call_args.args[0], ["/usr/bin/wpctl", "set-mute", "58", expected])
            self.assertEqual(self.route.change_control(b"43"), {"state": "level", "level": 43})
            self.assertEqual(cmd.call_args.args[0], ["/usr/bin/wpctl", "set-volume", "58", "0.43"])
            self.assertEqual(cmd.call_count, 3)

    def test_refuses_unverified_stream_and_other_shapes(self):
        with mock.patch.object(self.route, "verified", return_value=None), mock.patch("tray_audio_route.subprocess.run") as cmd:
            for value in (b'{"mute":true}', b'{"mute":7}', b"true", b"58", b"-1"):
                with self.assertRaises(ValueError):
                    self.route.change_control(value)
            cmd.assert_not_called()
