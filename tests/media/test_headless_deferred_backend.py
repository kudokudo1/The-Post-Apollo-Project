"""No-hardware guard cases for deferred Hi-Fi commands and their real CLI."""
import contextlib
import io
from pathlib import Path
import sys
import unittest
from unittest.mock import patch

from test_headless_controller import FakeMpd, MediaController, ROOT
from test_staged_deck_radio import StagedRadioTests

sys.path.insert(0, str(ROOT / "scripts" / "media"))
import media_controller_cli


class DeferredBackend(unittest.TestCase):
    def test_pin_exact_owner_and_loaded_before_any_play_wire_command(self):
        wire = FakeMpd()
        controller = MediaController(wire)
        ref = {"source":"local-mpd", "kind":"track", "id":"music/one.ogg"}
        def request(op, **args):
            return controller.request({"version":1, "id":"test", "op":op, "args":args})
        self.assertTrue(request("load", ref=ref)["ok"])
        observed = request("snapshot")
        stamp = {k: observed["result"][k] for k in ("ownerEpoch","generation")}
        ident = {"queueId": observed["result"]["loaded"]["queueId"], "ref":ref}
        self.assertEqual(observed["ownerEpoch"], stamp["ownerEpoch"])
        self.assertEqual(observed["generation"], stamp["generation"])
        wire.calls.clear()
        for change, code in (
            ({"expectedController": dict(stamp,ownerEpoch=MediaController(FakeMpd()).owner_epoch)}, "STALE_CONTROLLER"),
            ({"expectedController": dict(stamp,generation=stamp["generation"]-1)}, "STALE_CONTROLLER"),
            ({"expectedController": dict(stamp,generation=True)}, "STALE_CONTROLLER"),
            ({"expectedLoaded": dict(ident,queueId="999")}, "STALE_LOADED_MEDIA"),
            ({"expectedLoaded": {"stageId":"a"*32,"ref":ref}}, "RADIO_STAGE_CHANGED"),
            ({"expectedLoaded": dict(ident,ref=dict(ref,id="music/two.ogg"))}, "STALE_LOADED_MEDIA"),
        ):
            args={"expectedController":stamp,"expectedLoaded":ident,**change}
            self.assertEqual(request("play", **args)["error"]["code"], code)
        self.assertFalse(wire.calls)
        self.assertTrue(request("play",expectedLoaded=ident,expectedController=stamp)["ok"])
        self.assertEqual([x for x in wire.calls if x[0]=="playid"],[("playid",ident["queueId"])])
        self.assertEqual(request("play",expectedLoaded=ident,expectedController=stamp)["error"]["code"],
                         "STALE_CONTROLLER")
        self.assertEqual([x for x in wire.calls if x[0]=="playid"],[("playid",ident["queueId"])])
        stale = request("load",ref=dict(ref,id="music/two.ogg"),expectedController=stamp)
        self.assertEqual(stale["error"]["code"],"STALE_CONTROLLER")
        self.assertFalse([x for x in wire.calls if x[0]=="addid"])

    def test_staged_target_also_checks_generation_before_cue_or_play(self):
        ctl, wire, relay, a, b = StagedRadioTests().controller()
        staged=ctl.dispatch("load", {"ref":a})["loaded"]
        stamp={k: ctl.snapshot()[k] for k in ("ownerEpoch","generation")}
        ident={"stageId":staged["stageId"],"ref":a}
        newer=ctl.dispatch("load", {"ref":b})["loaded"]
        current={k: ctl.snapshot()[k] for k in ("ownerEpoch","generation")}
        with self.assertRaisesRegex(Exception,"Controller changed"):
            ctl.dispatch("play",{"expectedController":stamp,"expectedLoaded":ident})
        with self.assertRaisesRegex(Exception,"staged Deck station changed"):
            ctl.dispatch("play",{"expectedController":current,"expectedLoaded":ident})
        self.assertFalse(wire.queue_items)
        self.assertEqual(relay.counter,0)
        ctl.dispatch("play",{"expectedController":current,
            "expectedLoaded":{"stageId":newer["stageId"],"ref":b}})
        self.assertEqual(len(wire.queue_items),1)
        self.assertEqual(relay.counter,1)
        self.assertIsNotNone(wire.playing_id)

    def test_real_cli_serializes_queue_or_stage_and_refuses_combination(self):
        prefix=["cli", "--expect-owner-epoch", "f"*32, "--expect-generation", "7", "play",
                "--expect-source", "radio-browser", "--expect-media-id=station-A"]
        ref={"source":"radio-browser","kind":"station","id":"station-A"}
        for flag,key,ident in (
            ("--expect-queue-id","queueId","20"),("--expect-stage-id","stageId","c"*32)
        ):
            with self.subTest(flag=flag), patch.object(sys,"argv",prefix+[flag,ident]),                     patch.object(media_controller_cli,"default_socket",return_value=Path("/no-real-socket")),                     patch.object(media_controller_cli,"send",return_value={"ok":True}) as send,                     contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(media_controller_cli.main(),0)
                self.assertEqual(send.call_args.args[2], {
                    "expectedController":{"ownerEpoch":"f"*32,"generation":7},
                    "expectedLoaded":{key:ident,"ref":ref},
                })
        with patch.object(sys,"argv",prefix+["--expect-stage-id","c"*32,"--expect-queue-id","20"]),                 patch.object(media_controller_cli,"send") as send, contextlib.redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit): media_controller_cli.main()
            send.assert_not_called()
