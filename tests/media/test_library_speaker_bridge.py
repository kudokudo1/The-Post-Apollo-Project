"""Contract proof for the single lease spanning Receiver and private PX-6 LIB."""
import os
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import test_socket_defined_audio_patch  # Sets up repo audio/media imports.
import hifi_deck_out as deck
from hifi_library_speaker_bridge import PrivateLibrarySpeakerBridge
from px6_speaker_mix import PREFIX


def row(kind, id, **props):
    return {"id": id, "type": "PipeWire:Interface:" + kind,
            "info": {"props": {"object.serial": 1000 + id, **props}}}


class PipeWireFixture:
    def __init__(self):
        self.entries = []
        self.env = os.environ.copy()
        for id in (50, 51, 52, 53):
            self.entries.append(row("Client", id, **{"pipewire.sec.pid": id}))
        self.sink(1, deck.DECK_OUT, 50)
        self.sink(2, "post_apollo_receiver_in_1")
        self.sink(3, PREFIX + "lib")
        self.sink(4, PREFIX + "speaker")
        self.sink(5, "fixture-chosen")
        self.sink(6, "fixture-default")
        self.stream(7, deck.STREAM, "Output", 51)
        self.stream(8, PREFIX + "lib-capture", "Input", 52)
        self.stream(9, PREFIX + "lib-playback", "Output", 52)
        self.stream(10, PREFIX + "speaker-device-capture", "Input", 53)
        self.stream(11, PREFIX + "speaker-device-send", "Output", 53)
        self.wired = []
        for a, b in ((7, 1), (3, 8), (9, 4), (4, 10), (11, 5)):
            for ch in range(2):
                self.edge(a * 10 + 3 + ch, b * 10 + 1 + ch)
                self.wired.append((a * 10 + 3 + ch, b * 10 + 1 + ch))

    def sink(self, id, name, client=None):
        self.entries.append(row("Node", id, **{"node.name": name,
            "media.class": "Audio/Sink", "factory.name": "support.null-audio-sink",
            "client.id": client}))
        self.ports(id, "in")
        self.ports(id, "out", monitor=True)

    def stream(self, id, name, direction, client):
        self.entries.append(row("Node", id, **{"node.name": name,
            "media.class": f"Stream/{direction}/Audio", "client.id": client}))
        self.ports(id, "in" if direction == "Input" else "out")

    def ports(self, node, direction, monitor=False):
        for c, ch in enumerate(deck.CHANNELS):
            self.entries.append(row("Port", node * 10 + (1 if direction == "in" else 3) + c,
                **{"node.id": node, "port.direction": direction, "audio.channel": ch, "port.monitor": monitor}))

    def edge(self, src, dst, marker=None):
        entry = row("Link", 1000 + len(self.entries), **{"post-apollo.deck-out.link": marker})
        entry["info"].update({"output-port-id": src, "input-port-id": dst})
        self.entries.append(entry)
        return entry

    def snapshot(self):
        return self.entries[:]

    def cli(self, commands):
        links = []
        for command in commands:
            _, _, src, _, dst, _, _, token, _ = command.split()
            links.append(self.edge(int(src), int(dst), token.partition("=")[2]))
        return SimpleNamespace(poll=lambda: None, links=links)


class SpeakerLeaseTest(unittest.TestCase):
    def setUp(self):
        self.g = PipeWireFixture()
        def process(id):
            return SimpleNamespace(pid=id, poll=lambda: None)
        mix = SimpleNamespace(session=SimpleNamespace(fixture=True), prefix=PREFIX,
            processes={"lib": process(52)}, capture={"lib": (3, 1003)},
            playback={"lib": (9, 1009)}, speaker=(4, 1004),
            speaker_name=PREFIX + "speaker", input_name=lambda strip: PREFIX + strip)
        speaker = SimpleNamespace(mix=mix, ready=lambda: True, process=process(53), serial=1005,
            dest=(5, 1005), recv_name=PREFIX + "speaker-device-capture",
            send_name=PREFIX + "speaker-device-send")
        with patch("hifi_library_speaker_bridge.assert_private_graph"):
            self.bridge = PrivateLibrarySpeakerBridge(self.g, mix, speaker)
        def stop(owner):
            if owner:
                for link in owner.links:
                    if link in self.g.entries:
                        self.g.entries.remove(link)
        patcher = patch("hifi_deck_out.stop", stop)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.make = lambda bridge: deck.LibraryDeckOut(self.g, deck.sink(self.g.entries, deck.DECK_OUT),
                                       process(50), process(51), speaker_bridge=bridge)

    def test_receiving_only_mode_unchanged(self):
        route = self.make(None)
        route.attach("receiver:in-1", "a" * 32)
        self.assertEqual(set(deck.connections(self.g.entries)) - set(self.g.wired), {(73, 21), (74, 22)})

    def test_same_owner_across_both_stereo_legs_and_no_fallback(self):
        route = self.make(self.bridge)
        route.attach("receiver:in-1", "a" * 32)
        self.assertEqual(route.state, "linked")
        owned = set(deck.connections(self.g.entries)) - set(self.g.wired)
        self.assertEqual(owned, {(73, 21), (74, 22), (23, 31), (24, 32)})
        route.release("b" * 32)
        self.assertEqual(route.state, "linked")
        route.release("a" * 32)
        self.assertEqual(set(deck.connections(self.g.entries)), set(self.g.wired))

    def test_each_endpoint_loss_retires_both_legs(self):
        for missing in (2, 5, 7):
            with self.subTest(missing=missing):
                route = self.make(self.bridge)
                route.attach("receiver:in-1", "a" * 32)
                entry, = (n for n in self.g.entries if n["type"] == deck.NODE and n["id"] == missing)
                self.g.entries.remove(entry)
                route.tick(force=True)
                self.assertEqual(route.state, "lost")
                self.assertEqual(set(deck.connections(self.g.entries)), set(self.g.wired))
                self.g.entries.append(entry)

    def test_existing_duplicate_is_not_claimed(self):
        route = self.make(self.bridge)
        route.attach("receiver:in-1", "a" * 32)
        foreign = self.g.edge(23, 31)
        route.tick(force=True)
        self.assertEqual(route.state, "lost")
        self.assertIn(foreign, self.g.entries)

    def test_recycled_id_is_not_same_source(self):
        route = self.make(self.bridge)
        route.attach("receiver:in-1", "a" * 32)
        stream, = (n for n in self.g.entries if n["type"] == deck.NODE and n["id"] == 7)
        deck.props(stream)["object.serial"] = 9007
        route.tick(force=True)
        self.assertEqual(route.state, "lost")
        self.assertEqual(set(deck.connections(self.g.entries)), set(self.g.wired))

    def test_existing_lib_feed_is_never_moved(self):
        route = self.make(self.bridge)
        self.g.edge(163, 31)
        before = deck.connections(self.g.entries)
        with self.assertRaises(ValueError):
            route.attach("receiver:in-1", "a" * 32)
        self.assertEqual(deck.connections(self.g.entries), before)


if __name__ == "__main__":
    unittest.main()
