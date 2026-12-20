"""Radio's private jack-to-RAD owner contract, using deterministic graph objects."""
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from test_library_speaker_bridge import PipeWireFixture
import hifi_deck_out as deck
from hifi_radio_patch_private import PrivateRadioDeckOut, RADIO_DECK_OUT, RADIO_STREAM
from px6_speaker_mix import PREFIX


class RadioPatchTest(unittest.TestCase):
    def setUp(self):
        self.g = PipeWireFixture()
        for entry in self.g.entries:
            p = deck.props(entry)
            n = p.get("node.name")
            if n == deck.DECK_OUT:
                p["node.name"] = RADIO_DECK_OUT
            if n == deck.STREAM:
                p["node.name"] = RADIO_STREAM
            if n and n.startswith(PREFIX + "lib"):
                p["node.name"] = n.replace(PREFIX + "lib", PREFIX + "rad")
        self.g.sink(16, "post_apollo_receiver_in_2")
        def process(pid):
            return SimpleNamespace(pid=pid, poll=lambda: None)
        mix = SimpleNamespace(session=SimpleNamespace(fixture=True), prefix=PREFIX,
            processes={"rad": process(52)}, capture={"rad": (3, 1003)},
            playback={"rad": (9, 1009)}, speaker=(4, 1004),
            speaker_name=PREFIX + "speaker", input_name=lambda strip: PREFIX + strip)
        speaker = SimpleNamespace(mix=mix, ready=lambda: True, process=process(53),
            serial=1005, dest=(5, 1005), recv_name=PREFIX + "speaker-device-capture",
            send_name=PREFIX + "speaker-device-send")
        with patch("hifi_library_speaker_bridge.assert_private_graph"):
            self.route = PrivateRadioDeckOut(self.g, deck.sink(self.g.entries, RADIO_DECK_OUT),
                          process(50), process(51), mix=mix, speaker=speaker)

        def stop(owner):
            if owner:
                for link in owner.links:
                    if link in self.g.entries:
                        self.g.entries.remove(link)
        p = patch("hifi_deck_out.stop", stop)
        p.start()
        self.addCleanup(p.stop)
        self.addCleanup(self.route.unpatch)

    def seat(self, **override):
        return self.route.seat_radio(**{"source": "hifi:deck-out", "receiver": "receiver:in-1",
            "send": "receiver:send-2", "strip": "px6:rad-in", "speaker_serial": 1005,
            "ticket": "a"*32, **override})

    def test_radio_seat_unseat_reseat(self):
        unrelated = self.g.edge(700, 61)
        self.seat()
        self.assertEqual(self.route.state, "linked")
        p = set(deck.connections(self.g.entries)) - set(self.g.wired) - {(700,61)}
        self.assertEqual(p, {(73,21),(74,22),(23,31),(24,32)})
        self.route.unseat_radio("b"*32)
        self.assertEqual(self.route.state, "linked")
        self.route.unseat_radio("a"*32)
        self.assertIsNone(self.route.seat)
        self.seat(receiver="receiver:in-2",ticket="b"*32)
        p = set(deck.connections(self.g.entries)) - set(self.g.wired) - {(700,61)}
        self.assertEqual(p, {(73,161),(74,162),(163,31),(164,32)})
        self.assertIn(unrelated,self.g.entries)

    def test_foreign_or_unseated_socket_cannot_arm(self):
        for change in ({"source":"px7:replay-out"}, {"receiver":"receiver:send-1"},
                       {"send":"receiver:send-1"}, {"strip":"px6:lib-in"},
                       {"speaker_serial":1006}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.seat(**change)
        with self.assertRaises(ValueError):
            self.route.attach("receiver:in-1","a"*32)
        self.assertEqual(set(deck.connections(self.g.entries)),set(self.g.wired))

    def test_other_player_is_never_radio(self):
        for entry in self.g.entries:
            p = deck.props(entry)
            if p.get("node.name") == RADIO_STREAM:
                p["node.name"] = deck.STREAM
        self.seat()
        self.assertEqual(self.route.state,"waiting")
        self.assertEqual(set(deck.connections(self.g.entries)),set(self.g.wired))

    def test_loss_never_falls_back(self):
        for n in (2,3,5,7):
            with self.subTest(missing=n):
                self.seat()
                before = [e for e in self.g.entries if e["type"] == deck.NODE and e["id"] == n]
                self.g.entries.remove(before[0])
                self.route.tick(force=True)
                self.assertEqual(self.route.state,"lost")
                self.assertIsNone(self.route.seat)
                self.assertEqual(set(deck.connections(self.g.entries)),set(self.g.wired))
                self.g.entries.extend(before)


if __name__ == "__main__":
    unittest.main()
