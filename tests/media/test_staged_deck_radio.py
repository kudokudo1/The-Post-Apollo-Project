"""Dedicated guarded Radio: staged intent is not an MPD queue item."""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from dedicated_hifi_owner import OwnedLocalController
from headless_mpd import MediaBackendError
from media_controller import MediaController
from radio_browser_catalog import RadioBrowserCatalogSource
from test_radio_stream_relay import GuardedFakeMpd, RelayFake, station, URL_A, URL_B


class StagedRadioTests(unittest.TestCase):
    def controller(self, dedicated=True):
        backend, relay = GuardedFakeMpd(), RelayFake()
        controller = (OwnedLocalController(backend, object(), relay) if dedicated
                      else MediaController(backend=backend, radio_relay=relay))
        controller.sources["radio-browser"] = RadioBrowserCatalogSource(
            fetch=lambda params: [station(URL_A, "Station A"), station(URL_B, "Station B")],
            relay=relay)
        items = controller.dispatch("search", {"source": "radio-browser", "query": ""})["browse"]["items"]
        return controller, backend, relay, *(item["ref"] for item in items)

    def test_ten_replacements_only_play_allocates_and_moves_audio(self):
        ctl, backend, relay, a, b = self.controller()
        original = ctl.dispatch("load", {"ref": a})["loaded"]
        self.assertIsNone(original["queueId"])
        self.assertFalse(backend.queue_items)
        ctl.dispatch("play", {"expectedLoaded": {"stageId": original["stageId"], "ref": a}})
        playing = backend.playing_id
        staged = []
        for ref in (b, a) * 5:
            pending = ctl.dispatch("load", {"ref": ref})["loaded"]
            staged.append(pending)
            self.assertIsNone(pending["queueId"])
            self.assertEqual(len(backend.queue_items), 1)
            self.assertEqual(relay.counter, 1)
            self.assertEqual(backend.playing_id, playing)
        self.assertEqual(len({entry["stageId"] for entry in staged}), 10)
        snapshot = ctl.snapshot()
        self.assertEqual(snapshot["playing"]["queueId"], playing)
        self.assertEqual(snapshot["playing"]["ref"], a)
        self.assertIsNone(snapshot["radioHealth"])
        end = ctl.dispatch("load", {"ref": b})["loaded"]
        duplicate = ctl.dispatch("load", {"ref": b})["loaded"]
        self.assertEqual(end["stageId"], duplicate["stageId"])
        with self.assertRaisesRegex(MediaBackendError, "changed"):
            ctl.dispatch("play", {"expectedLoaded": {"stageId": staged[0]["stageId"], "ref": b}})
        self.assertEqual(backend.playing_id, playing)
        ctl.dispatch("play", {"expectedLoaded": {"stageId": end["stageId"], "ref": b}})
        self.assertEqual(len(backend.queue_items), 2)
        self.assertNotEqual(backend.playing_id, playing)
        self.assertNotIn("stageId", ctl.snapshot()["loaded"])
        self.assertEqual(relay.counter, 2)
        self.assertFalse(any(call[0] == "deleteid" for call in backend.calls))

    def test_failed_cue_and_play_keep_old_ownership_and_retry_exactly_once(self):
        ctl, backend, relay, a, b = self.controller()
        ctl.dispatch("load", {"ref": a})
        ctl.dispatch("play")
        playing = backend.playing_id
        pending = ctl.dispatch("load", {"ref": b})["loaded"]
        original_cue, original_play = backend.cue, backend.play_id

        def reject_add(_prepared):
            raise MediaBackendError("BACKEND_REJECTED", "Fixture rejected addid")
        backend.cue = reject_add
        with self.assertRaisesRegex(MediaBackendError, "Fixture rejected"):
            ctl.dispatch("play")
        self.assertEqual(ctl.snapshot()["loaded"]["stageId"], pending["stageId"])
        self.assertEqual(backend.playing_id, playing)
        self.assertEqual(len(backend.queue_items), 1)

        def reject_play(_queue_id):
            raise MediaBackendError("BACKEND_REJECTED", "Fixture rejected playid")
        backend.cue, backend.play_id = original_cue, reject_play
        with self.assertRaisesRegex(MediaBackendError, "Fixture rejected"):
            ctl.dispatch("play")
        self.assertEqual(ctl.snapshot()["loaded"]["stageId"], pending["stageId"])
        self.assertEqual(backend.playing_id, playing)
        self.assertEqual(len(backend.queue_items), 2)
        with self.assertRaisesRegex(MediaBackendError, "Previous PLAY"):
            ctl.dispatch("load", {"ref": a})
        local = {"source": "local-mpd", "kind": "track", "id": "music/one.ogg"}
        queued_local = ctl.dispatch("load", {"ref": local})["loaded"]
        self.assertEqual(queued_local["ref"], local)
        backend.play_id = original_play
        ctl.dispatch("play")
        self.assertEqual(backend.playing_id, queued_local["queueId"])
        ctl.dispatch("load", {"ref": b})
        ctl.dispatch("play")
        self.assertEqual(len(backend.queue_items), 3)
        self.assertNotEqual(backend.playing_id, playing)

    def test_unknown_addid_refuses_duplicate_and_shared_load_keeps_legacy_queue(self):
        ctl, backend, _relay, a, _b = self.controller()
        ctl.dispatch("load", {"ref": a})
        original = backend.cue
        def ambiguous(prepared):
            original(prepared)
            raise MediaBackendError("BACKEND_OFFLINE", "Reply lost")
        backend.cue = ambiguous
        with self.assertRaisesRegex(MediaBackendError, "Reply lost"):
            ctl.dispatch("play")
        with self.assertRaisesRegex(MediaBackendError, "could have queued"):
            ctl.dispatch("play")
        self.assertEqual(len(backend.queue_items), 1)
        self.assertIsNone(backend.playing_id)

        shared, competing, _relay, a, _b = self.controller(dedicated=False)
        loaded = shared.dispatch("load", {"ref": a})["loaded"]
        self.assertNotIn("stageId", loaded)
        self.assertEqual(len(competing.queue_items), 1)
        self.assertIsNone(competing.playing_id)
