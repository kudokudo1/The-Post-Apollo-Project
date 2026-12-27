import importlib
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch, Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
bridge = importlib.import_module("px6_patch_input")


class SpeakerTicket(unittest.TestCase):
    def test_unknown_or_split_mode_refuses_before_owner_lookup(self):
        with patch.object(bridge,"resolve_output") as resolve:
            for mode in ("split", "fake", None):
                with self.assertRaisesRegex(ValueError,"MODE UNAVAILABLE"):
                    bridge.plan([], "optical:line-out", "a"*32, mode=mode)
            resolve.assert_not_called()

    def test_wrongSelectedSpeakerAndOldPatchStreamStopBeforeLinkPlanning(self):
        producer = Mock(node_id=33, local_speaker_serial="196")
        manifest = {"output":"112", "strips":{"patch":{"id":41,"serial":"81"}}}
        with patch.object(bridge,"resolve_output",return_value=producer), \
                patch.object(bridge,"secure_read",return_value=json.dumps(manifest)), \
                patch.object(bridge,"owner_manifest"), patch.object(bridge,"exact_sink") as sink:
            for stale in ([41,"81","113"], [41,"85","112"], [42,"81","112"]):
                with self.assertRaisesRegex(ValueError,"SPEAKER CHANGED"):
                    bridge.plan([], "optical:line-out", "a"*32, stale)
            sink.assert_not_called()
            # A valid ticket cannot bypass the AUX separation already in main.
            producer.local_speaker_serial = "112"
            with self.assertRaisesRegex(ValueError,"REQUIRE DIFFERENT SPEAKERS"):
                bridge.plan([], "hifi:line-out", "a"*32, [41,"81","112"])
            sink.assert_not_called()
            producer.local_speaker_serial = "196"
            # A matching ticket proceeds to the normal ownership/graph checks.
            with self.assertRaises(KeyError):
                bridge.plan([], "optical:line-out", "a"*32, [41,"81","112"])
            sink.assert_called_once()


if __name__ == "__main__":
    unittest.main()
