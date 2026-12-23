"""Production LIB lease tests on a synthetic graph; no device is opened."""
import json
from pathlib import Path
import stat
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

import test_socket_defined_audio_patch  # Disjoint fixture import paths.
from test_library_speaker_bridge import PipeWireFixture, row
import hifi_deck_out as deck
import hifi_deck_out_lease as client
from hifi_library_px6 import LibraryPx6Patch, LibrarySpeakerBridge
from px6_speaker_mix import PREFIX
from px6_speaker_session import LIVE_PREFIX
from dedicated_hifi_owner import OwnedLocalController
from headless_mpd import MediaBackendError
import hifi_persistent_player as owner_start


class LibraryPx6Contract(unittest.TestCase):
    def setUp(self):
        self.graph = PipeWireFixture()
        for node in self.graph.entries:
            props = deck.props(node)
            if str(props.get("node.name", "")).startswith(PREFIX):
                props["node.name"] = props["node.name"].replace(PREFIX,LIVE_PREFIX,1)
            if node["type"] == deck.NODE and node["id"] == 5:
                props["device.id"] = 910
        self.graph.entries.append(row("Device", 910, **{"device.api":"alsa"}))
        self.tmp = tempfile.TemporaryDirectory(prefix="library-px6-fixture-")
        self.addCleanup(self.tmp.cleanup)
        self.bridge = LibrarySpeakerBridge(self.tmp.name)
        self.bridge.manifest.parent.mkdir(mode=0o700)
        self.bridge.manifest.write_text(json.dumps({"version":1,"prefix":LIVE_PREFIX,"output":"1005",
            "inputs":{"lib":{"id":3,"serial":"1003"}},"strips":{"lib":{"id":9,"serial":"1009"}}}))
        self.bridge.manifest.chmod(0o600)

        def stop(handle):
            for link in getattr(handle,"links",[]):
                if link in self.graph.entries:
                    self.graph.entries.remove(link)
        stopper = patch("hifi_deck_out.stop",stop)
        stopper.start()
        self.addCleanup(stopper.stop)
        def proc(pid):
            return SimpleNamespace(pid=pid,poll=lambda: None)
        self.lease = LibraryPx6Patch(self.graph,deck.sink(self.graph.entries,deck.DECK_OUT),
            proc(50),proc(51),speaker_bridge=self.bridge)
        self.request = {"action":"attach","ticket":"a"*32,"socket":"receiver:in-1",
                        "send":"receiver:send-1","strip":"px6:lib-in"}

    def remove(self, kind, ident):
        entry, = [e for e in self.graph.entries if e["type"] == kind and e["id"] == ident]
        self.graph.entries.remove(entry)
        return entry

    def test_real_verifier_exact_pinned_speaker_and_stereo(self):
        target, _ = self.bridge.verify_output(self.graph.entries)
        self.assertEqual(target["id"],3)
        self.assertEqual(self.lease.exchange(self.request)["state"],"linked")
        original=set(self.graph.wired)
        self.assertEqual(set(deck.connections(self.graph.entries))-original,{(73,21),(74,22),(23,31),(24,32)})
        self.lease.exchange({"action":"release","ticket":"b"*32})
        self.assertEqual(self.lease.state,"linked")
        self.remove(deck.NODE,5)
        self.lease.tick(force=True)
        self.assertEqual(self.lease.status(),{"state":"lost","socket":""})
        self.assertEqual(set(deck.connections(self.graph.entries)),original)
        self.assertFalse(any(inp in (61,62) for _,inp in deck.connections(self.graph.entries)))

    def test_waiting_lease_has_no_links_and_clears_if_speaker_dies(self):
        self.remove(deck.NODE,7)  # MPD has not opened a playback stream.
        self.assertEqual(self.lease.exchange(self.request),{"state":"waiting","socket":"receiver:in-1"})
        self.assertEqual(set(deck.connections(self.graph.entries)),set(self.graph.wired))
        self.remove(deck.NODE,5)
        self.lease.tick(force=True)
        self.assertEqual(self.lease.status(),{"state":"lost","socket":""})

    def test_foreign_feed_and_other_program_roles_rejected(self):
        for change in [{"send":"receiver:send-2"},{"strip":"px6:rad-in"},{"autoplay":True},{"ticket":"no"}]:
            with self.subTest(change=change),self.assertRaises(ValueError):
                self.lease.exchange({**self.request,**change})
        foreign=self.graph.edge(193,31)
        edges=set(deck.connections(self.graph.entries))
        with self.assertRaises(ValueError):
            self.lease.exchange(self.request)
        self.assertEqual(set(deck.connections(self.graph.entries)),edges)
        self.assertIn(foreign,self.graph.entries)

    def test_controller_does_not_switch_modes_or_upgrade_normal_owner(self):
        owner=SimpleNamespace(deck_out=self.lease,allowed={"local-mpd"},optical_take=None)
        with self.assertRaises(MediaBackendError):
            OwnedLocalController.dispatch(owner,"library_deck_out",{"action":"status"})
        owner.deck_out=None
        with self.assertRaises(MediaBackendError):
            OwnedLocalController.dispatch(owner,"library_px6_deck_out",self.request)

    def test_fresh_owner_start_never_replaces_running_library(self):
        proc=Mock(return_value=SimpleNamespace(returncode=0))
        with patch.object(owner_start,"inspect",return_value={"state":"ready","peer":"31:42"}),              patch.object(owner_start.subprocess,"run",proc):
            with self.assertRaisesRegex(RuntimeError,"Existing Library left untouched"):
                owner_start.ensure("library",None,None,self.tmp.name,library_speaker=True)
        proc.assert_not_called()
        with patch.object(owner_start,"inspect",side_effect=[{"state":"idle"},{"state":"ready","peer":"31:42","librarySpeaker":True}]),              patch.object(owner_start.subprocess,"run",proc), patch.object(owner_start,"runtime",return_value=Path(self.tmp.name)):
            report=owner_start.ensure("library",None,None,self.tmp.name,library_speaker=True)
        self.assertTrue(report["librarySpeaker"])
        argv=proc.call_args.args[0]
        self.assertIn("--px6-lib",argv)
        self.assertNotIn("--deck-out",argv)
        self.assertNotIn("--sink-node",argv)
        self.assertNotIn("--sink-serial",argv)

    def test_ui_lease_carries_exact_roles_and_unpatches_on_eof(self):
        answer={"ok":True,"result":{"state":"linked","socket":"receiver:in-1"}}
        with patch.object(client.sys,"argv",["lease","31:42","receiver:in-1","--library-speaker"]),              patch.object(client.signal,"signal"), patch.object(client.os,"fstat",return_value=Mock(st_mode=stat.S_IFIFO)),              patch.object(client.select,"select",side_effect=[([],[],[]),([],[],[]),([client.sys.stdin],[],[])]),              patch.object(client,"default_socket",return_value=Path("/fixture/owned-hifi.sock")),              patch.object(client,"send",return_value=answer) as send, patch("builtins.print"):
            self.assertIn(client.main(), (None,0))
        calls=[c.args for c in send.call_args_list]
        self.assertEqual([c[2]["action"] for c in calls],["attach","renew","release"])
        self.assertEqual({c[1] for c in calls},{"library_px6_deck_out"})
        self.assertEqual({c[0].name for c in calls},{"owned-hifi.sock"})
        self.assertEqual((calls[0][2]["send"],calls[0][2]["strip"]),("receiver:send-1","px6:lib-in"))
        self.assertEqual(len({c[2]["ticket"] for c in calls}),1)
        self.assertEqual({c.kwargs["owner_peer"] for c in send.call_args_list},{"31:42"})


if __name__ == "__main__":
    unittest.main()
