"""Simulated exact PipeWire CUE graph: the default graph is never touched."""
from pathlib import Path
import os
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import patch

root = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(root / "scripts" / area) for area in ("audio", "media")]
from px6_cue_private import PrivateCue
from hifi_deck_out import props


def row(kind, ident, **props):
    return {"id": ident, "type": "PipeWire:Interface:" + kind,
            "info": {"props": {"object.serial": ident + 1000, **props}}}


class Fixture:
    def __init__(self):
        self.env = os.environ.copy()
        self.items = []
        self.requests = []
        self.prefix = "pa-patch-fixture-px6-"
        self.session = SimpleNamespace(fixture=True)
        self.speaker_name = self.prefix + "speaker"
        self.speaker = (1, 1001)
        self.capture = {"lib": (2, 1002), "rec": (3, 1003)}
        self.main = SimpleNamespace(mix=self, serial=1004, dest=(4, 1004), ready=lambda: True)
        for ident, name in [(1, self.speaker_name), (2, self.input_name("lib")),
                            (3, self.input_name("rec")), (4, "fixture-main"),
                            (5, "fixture-cue"), (6, "fixture-unrelated")]:
            self.add_node(ident, name, "Audio/Sink")
        self.items += [row("Client", 51, **{"pipewire.sec.pid": 71}),
                       row("Client", 52, **{"pipewire.sec.pid": 72})]

    def add_node(self, ident, name, cls, client=None):
        self.items.append(row("Node", ident, **{"node.name": name, "media.class": cls,
                          "factory.name": "support.null-audio-sink", "client.id": client}))
        kinds = ("in", "out") if cls == "Audio/Sink" else (("in",) if "/Input/" in cls else ("out",))
        for d in kinds:
            for i, c in enumerate(("FL", "FR")):
                self.items.append(row("Port", ident * 100 + (1 if d == "in" else 3) + i,
                                  **{"node.id": ident, "audio.channel": c, "port.direction": d,
                                     "port.monitor": cls == "Audio/Sink" and d == "out"}))

    def input_name(self, strip):
        return self.prefix + strip

    def _wired(self, _, strip):
        return strip in self.capture

    def snapshot(self):
        return self.items[:]

    def command(self, *parts):
        self.requests.append(parts)

    def link(self, a, b, token):
        entry = row("Link", 10000 + len(self.items), **{"post-apollo.deck-out.link": token})
        entry["info"].update({"output-port-id": a, "input-port-id": b})
        self.items.append(entry)
        return entry

    def spawn(self, cue, source, count):
        cap, send = cue.loop_names(source)
        self.add_node(7 + 2 * count, cap, "Stream/Input/Audio", 51 + count)
        self.add_node(8 + 2 * count, send, "Stream/Output/Audio", 51 + count)
        cue.loops[source] = SimpleNamespace(pid=71 + count, poll=lambda: None)

    def connect(self, cue):
        for i, source in enumerate(cue.sources):
            self.spawn(cue, source, i)
        cue.pins, _, desired, touched, _ = cue.inspect()
        assert not touched
        cue.handle = SimpleNamespace(poll=lambda: None)
        owned = [self.link(a,b,cue.token) for a,b in desired]
        cue.stack.callback(lambda: [self.items.remove(link) for link in owned if link in self.items])
        return desired


class CueTests(unittest.TestCase):
    def setUp(self):
        self.f = Fixture()

    def build(self, source="main", tracks=(), output_serial=1005):
        with patch("px6_cue_private.assert_private_graph"):
            return PrivateCue(self.f, self.f, self.f.main, source=source, tracks=tracks,
                              output_serial=output_serial)

    def test_main_is_separate_and_level_only_changes_cue(self):
        route = self.build()
        links = self.f.connect(route)
        self.assertEqual(links,{(103,701),(104,702),(803,501),(804,502)})
        baseline = self.f.link(603, 401, None)
        route.set_level(.3)
        self.assertEqual(self.f.requests,[("wpctl","set-volume","8","0.3")])
        route.__exit__()
        self.assertIn(baseline,self.f.items)
        self.assertFalse(route.ready())

    def test_multiple_explicit_tracks_not_main_or_unrelated(self):
        route = self.build("tracks",("recorder","library"))
        links = self.f.connect(route)
        self.assertEqual({a for a,b in links},{203,204,303,304,803,804,1003,1004})
        self.assertTrue(route.ready())

    def test_reject_same_sink_or_unrecognized_track(self):
        for source, tracks, serial in [("main",(),1004),("tracks",("mic",),1005),
             ("tracks",("library","library"),1005),("tracks",(),1005)]:
            with self.subTest(source=source, tracks=tracks, serial=serial), self.assertRaises(ValueError):
                self.build(source,tracks,serial)

    def test_output_loss_never_falls_back(self):
        route = self.build()
        self.f.connect(route)
        self.f.items[:] = [x for x in self.f.items if x["id"] != 5]
        self.assertFalse(route.ready())
        self.assertFalse(any(props(x).get("post-apollo.deck-out.link") == route.token for x in self.f.items))

    def test_foreign_cue_link_revokes_route_without_touching_foreign(self):
        route = self.build()
        self.f.connect(route)
        outside = self.f.link(803, 601, "outside")
        self.assertFalse(route.ready())
        self.assertIn(outside,self.f.items)


if __name__ == "__main__":
    unittest.main()
