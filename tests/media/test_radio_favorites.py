"""Saved stations use the existing radio controller without autoplay or search state."""
import unittest
from test_radio_stream_relay import GuardedFakeMpd, RelayFake, station, URL_A, URL_B
from dedicated_deck_radio_owner import DeckRadioController
from headless_mpd import MediaBackendError
from radio_browser_catalog import RadioBrowserCatalogSource


class RadioFavoritesTests(unittest.TestCase):
    def setUp(self):
        self.backend = GuardedFakeMpd()
        self.relay = RelayFake()
        self.controller = DeckRadioController(self.backend, object(), self.relay)
        self.rows = [station(URL_A, "Station A"), station(URL_B, "Station B")]
        self.requests = []

        def fetch(params):
            self.requests.append(params)
            return self.rows

        self.catalog = RadioBrowserCatalogSource(fetch=fetch, relay=self.relay)
        self.controller.sources["radio-browser"] = self.catalog
        self.a, self.b = [
            {"source": "radio-browser", "kind": "station", "id": row["stationuuid"]}
            for row in self.rows
        ]

    def send(self, operation, args=None):
        args = dict(args or {})
        if operation in self.controller.mutations:
            args["expectedController"] = {"ownerEpoch": self.controller.owner_epoch,
                                          "generation": self.controller.generation}
        if operation == "play" and "expectedLoaded" not in args:
            loaded = self.controller.loaded
            key = "stageId" if loaded.get("stageId") else "queueId"
            args["expectedLoaded"] = {key: loaded[key], "ref": loaded["ref"]}
        return self.controller.dispatch(operation, args)

    def test_saved_station_loads_after_restart_and_does_not_replace_browse_or_audio(self):
        # No search happened yet on the newly constructed controller.
        with self.assertRaisesRegex(MediaBackendError, "current radio results"):
            self.send("load", {"ref": self.a})
        original = self.send("load", {"ref": self.a, "favorite": True})["loaded"]
        self.assertEqual(original["ref"], self.a)
        self.assertIsNone(original["queueId"])
        self.assertEqual(self.requests[-1]["favorite_uuid"], self.a["id"])
        self.assertFalse(self.backend.queue_items)
        self.assertEqual(self.relay.counter, 0)
        self.assertIsNone(self.controller.snapshot()["browse"])
        self.send("play")
        playing = self.backend.playing_id

        self.rows = [station(URL_B, "Station B")]
        self.send("search", {"source": "radio-browser", "query": ""})
        browse = self.controller.snapshot()["browse"]
        staged = self.send("load", {"ref": self.b, "favorite": True})["loaded"]
        self.assertEqual(staged["ref"], self.b)
        self.assertEqual(self.controller.snapshot()["browse"], browse)
        self.assertEqual(self.backend.playing_id, playing)
        self.assertEqual(self.relay.counter, 1)
        self.rows = []
        self.send("search", {"source": "radio-browser", "query": ""})
        self.send("play", {"expectedLoaded": {"stageId": staged["stageId"], "ref": self.b}})
        self.assertNotEqual(self.backend.playing_id, playing)
        self.assertEqual(self.relay.counter, 2)

    def test_unsafe_wrong_or_duplicate_station_and_autoplay_refuse(self):
        for invalid in [[], [self.rows[1]], [self.rows[0], self.rows[0]],
                        [{**self.rows[0], "url_resolved": "https://127.0.0.1/internal"}],
                        [{**self.rows[0], "codec": "AAC"}]]:
            self.rows = invalid
            with self.assertRaisesRegex(MediaBackendError, "not available"):
                self.send("load", {"ref": self.a, "favorite": True})
        for invalid in [{"autoplay": True}, {"client": "weather"}, {"favorite": False},
                        {"ref": {**self.a, "id": URL_A}}]:
            with self.assertRaises(MediaBackendError):
                self.send("load", {"ref": self.a, "favorite": True, **invalid})
        self.assertFalse(self.backend.queue_items)
        self.assertEqual(self.relay.counter, 0)


if __name__ == "__main__":
    unittest.main()
