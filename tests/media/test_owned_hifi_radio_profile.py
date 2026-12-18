#!/usr/bin/env python3
"""No network or playback: exercise exact source, cue and owner policy."""
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from dedicated_hifi_owner import DECK_PRESET, GuardedDeckPreset, OwnedLocalController, owner_socket
from headless_mpd import MediaBackendError, MpdBackend


class Relay:
    uri = "http://127.0.0.1:43123/radio/" + "a"*64

    def __init__(self):
        self.registered = []

    def register(self, target):
        self.registered.append(target)
        return self.uri

    def owns(self, value):
        return value == self.uri and bool(self.registered)


class Backend(MpdBackend):
    required_kinds = ("mpd-local-track", "mpd-guarded-radio")

    def __init__(self):
        self.queued = None
        self.played = None

    def probe(self):
        return {"available": True, "reason": ""}

    def cue(self, request):
        assert request["requiredKind"] == "mpd-guarded-radio"
        assert self.radio_relay.owns(request["uri"])
        self.queued = request["uri"]
        return "7"

    def queue(self):
        return [{"queueId": "7", "ref": {"source": "direct-stream", "id": self.queued}}]

    def play_id(self, item):
        self.played = item

    def observe(self):
        return {"state": "play" if self.played else "stop", "current":
                {"queueId": self.played} if self.played else None, "observed": True}


def ref(src="direct-stream", url=DECK_PRESET, kind="stream"):
    return {"source": src, "kind": kind, "id": url}


class TestGuardedDeck(unittest.TestCase):
    def test_second_owner_explains_contention_and_never_replaces_existing_lock(self):
        with tempfile.TemporaryDirectory() as directory:
            socket = Path(directory) / "owned-hifi.sock"
            with owner_socket(socket):
                lock = socket.with_suffix(".lock")
                original = lock.stat().st_ino
                with self.assertRaisesRegex(RuntimeError, "DEDICATED PLAYER ALREADY RUNNING"):
                    with owner_socket(socket):
                        self.fail("second owner unexpectedly entered")
                self.assertEqual(lock.stat().st_ino, original)
            with owner_socket(socket):
                self.assertEqual(lock.stat().st_ino, original)

    def test_default_off_and_no_generic_preset(self):
        with self.assertRaises(MediaBackendError):
            OwnedLocalController(Backend(), None).dispatch("load", {"ref": ref()})
        relay = Relay()
        own = OwnedLocalController(Backend(), None, relay)
        for invalid in ("https://another.example.org/radio.mp3", "http://127.0.0.1/audio", "https://10.0.0.1/a"):
            with self.assertRaises(MediaBackendError):
                own.dispatch("load", {"ref": ref(url=invalid)})
        with self.assertRaises(MediaBackendError):
            own.dispatch("load", {"ref": ref(), "autoplay": True})
        with self.assertRaises(MediaBackendError):
            own.dispatch("load", {"ref": ref("youtube")})
        with self.assertRaises(MediaBackendError):
            own.dispatch("load", {"ref": ref(), "client": "weather-radio"})
        self.assertEqual(relay.registered, [])

    def test_exact_preset_cues_but_requires_a_valid_relay_to_play(self):
        relay, backend = Relay(), Backend()
        own = OwnedLocalController(backend, None, relay)
        prepared = own.dispatch("load", {"ref": ref()})
        self.assertEqual(relay.registered, [DECK_PRESET])
        self.assertEqual(prepared["loaded"]["ref"], ref())
        self.assertEqual(prepared["loaded"]["cueUri"], relay.uri)
        self.assertIsNone(backend.played)
        backend.queued = "http://127.0.0.1:43123/radio/" + "b"*64
        with self.assertRaises(MediaBackendError):
            own.dispatch("play")
        self.assertIsNone(backend.played)
        own.dispatch("load", {"ref": ref()})
        self.assertTrue(own.dispatch("play")["session"]["ownedByController"])


    def test_radio_requires_station_in_current_dedicated_result_batch(self):
        relay, backend = Relay(), Backend()
        own = OwnedLocalController(backend, None, relay)
        station = {"stationuuid": "c3082509-4676-4a65-8113-09a0444935e0",
                   "lastcheckok": 1, "hls": 0, "codec": "MP3",
                   "name": "Synthetic Station", "url_resolved": "https://example.org/live"}
        own.sources["radio-browser"]._fetch = lambda params: [station]
        result = own.dispatch("search", {"query": "Synthetic", "source": "radio-browser"})
        selected = result["browse"]["items"][0]["ref"]
        own.sources["radio-browser"]._fetch = lambda params: []
        own.dispatch("search", {"query": "Other", "source": "radio-browser"})
        with self.assertRaises(MediaBackendError):
            own.dispatch("load", {"ref": selected})
        self.assertEqual(relay.registered, [])
        self.assertIsNone(backend.played)


if __name__ == "__main__":
    unittest.main()
