"""Mic status is read-only and never guesses when the source changes."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
from px7_live_feed import observed_mic


def row(kind, ident, **props):
    return {"type": f"PipeWire:Interface:{kind}", "id": ident, "info": {"props": props}}


def source(ident, serial, hardware=6, **kwargs):
    return row("Node", ident, **{"media.class":"Audio/Source", "node.name":f"mic-{ident}",
                                 "device.id":hardware, "object.serial":serial, **kwargs})


class Graph:
    def __init__(self, snapshots, default=8, volume="Volume: 0.70\n"):
        self.snapshots = iter(snapshots)
        self.default = default
        self.volume = volume
        self.calls = []

    def graph(self):
        return next(self.snapshots)

    def command(self, *args):
        self.calls.append(args)
        if args == ("wpctl", "inspect", "@DEFAULT_AUDIO_SOURCE@"):
            return f"id {self.default}, type PipeWire:Interface:Node"
        if args[:2] == ("wpctl", "get-volume"):
            return self.volume
        raise AssertionError("status may not change audio or open capture")


class MicStatus(unittest.TestCase):
    hardware = row("Device", 6, **{"device.api":"alsa"})

    def test_reports_exact_unmuted_default_or_explicit_mic(self):
        entries = [self.hardware, source(8, 31), source(9, 33)]
        graph = Graph([entries, entries])
        self.assertEqual(observed_mic(graph, "default"), "31")
        self.assertEqual(graph.calls[-1], ("wpctl", "get-volume", "8"))
        explicit = Graph([entries, entries])
        self.assertEqual(observed_mic(explicit, "33"), "33")
        self.assertEqual(explicit.calls, [("wpctl", "get-volume", "9")])

    def test_muted_unknown_or_virtual_are_not_ready(self):
        entries = [self.hardware, source(8, 31)]
        for value in ("Volume: 0.70 [MUTED]", "unknown", ""):
            self.assertIsNone(observed_mic(Graph([entries], volume=value), "default"))
        self.assertIsNone(observed_mic(
            Graph([[self.hardware, source(8, 31, **{"node.virtual": True})]]), "default"))
        self.assertIsNone(observed_mic(Graph([entries], default=9), "default"))

    def test_changed_owner_fails_closed(self):
        entries = [self.hardware, source(8, 31)]
        moved = [self.hardware, source(9, 31)]
        self.assertIsNone(observed_mic(Graph([entries, moved]), "31"))
        with self.assertRaisesRegex(ValueError, "NO LONGER AVAILABLE"):
            observed_mic(Graph([entries, [self.hardware]]), "31")


if __name__ == "__main__":
    unittest.main()
