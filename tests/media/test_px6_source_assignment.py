"""Synthetic pw-dump graph contract for explicit PX-6 source routing."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "audio"))
from px6_source_assignment import CLIENT, NODE, PORT, SourceAssignment, plan_source_assignments


def source(node_id, serial, label="player", *, channels=("FL", "FR"), **props):
    node_props = {"node.name": label, "media.class": "Stream/Output/Audio", "object.serial": serial}
    node_props.update(props)
    return [
        {"type": NODE, "id": node_id, "info": {"props": node_props}},
        *({"type": PORT, "id": 100 + 10 * node_id + i, "info": {"props": {
            "node.id": node_id, "port.direction": "out", "audio.channel": channel,
        }}} for i, channel in enumerate(channels)),
    ]


class SourcePlannerTest(unittest.TestCase):
    def setUp(self):
        self.graph = source(3, 301) + source(4, 404, channels=("FR", "FL")) + source(5, 502)

    def test_exact_stereo_and_repeatable_order(self):
        pins = [("sys", 502), ("lib", "404"), ("sys", "301")]
        expect = (
            SourceAssignment("lib", 404, 4, "player", (141, 140)),
            SourceAssignment("sys", 301, 3, "player", (130, 131)),
            SourceAssignment("sys", 502, 5, "player", (150, 151)),
        )
        self.assertEqual(plan_source_assignments(self.graph, pins), expect)
        self.assertEqual(plan_source_assignments(reversed(self.graph), reversed(pins)), expect)

    def test_sys_only_gets_an_explicit_pin(self):
        self.assertEqual(plan_source_assignments(self.graph, []), ())
        result = plan_source_assignments(self.graph, [("lib", 301), ("sys", 502)])
        self.assertEqual([row.serial for row in result], [301, 502])
        for duplicate in (("sys", 301), ("lib", "301")):
            with self.assertRaises(ValueError):
                plan_source_assignments(self.graph, [("lib", 301), duplicate])

    def test_missing_serial_cannot_retarget_by_name_or_numeric_id(self):
        for stale in [3, 300, True, "0301", "-301", str(1 << 64)]:
            with self.subTest(stale=stale), self.assertRaises(ValueError):
                plan_source_assignments(self.graph, [("lib", 301), ("sys", stale)])

    def test_no_capture_sink_loopback_or_own_nodes(self):
        cases = [
            source(7, 700, **{"media.class": "Stream/Input/Audio"}),
            source(7, 700, **{"media.class": "Audio/Sink"}),
            source(7, 700, **{"media.class": "Audio/Source"}),
            source(7, 700, **{"stream.capture.sink": "true"}),
            source(7, 700, **{"device.class": "monitor"}),
            source(7, 700, **{"application.process.binary": "/usr/bin/pw-loopback"}),
            source(7, 700, "pa-patch-fixture-px6-sys-playback"),
            source(7, 700, "speaker copy", **{"node.group": "post-apollo-px6-main"}),
            source(7, 700, **{"client.id": 89}) + [
                {"type": CLIENT, "id": 89, "info": {"props": {"application.name": "PipeWire Loopback"}}}
            ],
        ]
        for graph in cases:
            with self.subTest(graph=graph), self.assertRaises(ValueError):
                plan_source_assignments(graph, [("sys", 700)])
        with self.assertRaises(ValueError):
            plan_source_assignments(self.graph, [("sys", 502)], owned_serials=["502"])

    def test_channel_ambiguity_cannot_create_partial_stereo(self):
        for channels in (("MONO",), ("FL",), ("FL", "FL"), ("FL", "FR", "FC")):
            with self.subTest(channels=channels), self.assertRaises(ValueError):
                plan_source_assignments(source(1, 77, channels=channels), [("sys", 77)])
        graph = source(1, 77)
        graph[2]["info"]["props"]["port.monitor"] = True
        with self.assertRaises(ValueError):
            plan_source_assignments(graph, [("sys", 77)])

    def test_ambiguous_serial_and_unknown_strip_fail_closed(self):
        for graph, pins in [
            (self.graph + source(7, 301), [("sys", 301)]),
            (self.graph, [("master", 301)]),
        ]:
            with self.subTest(pins=pins), self.assertRaises(ValueError):
                plan_source_assignments(graph, pins)


if __name__ == "__main__":
    unittest.main()

