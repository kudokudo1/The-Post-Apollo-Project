"""Exact source and speaker ownership test; never uses real PipeWire."""
from contextlib import contextmanager
from types import SimpleNamespace
from pathlib import Path
import sys
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts/media"))
import test_hifi_speaker_aux_policy as witness
from test_hifi_speaker_aux_policy import edge
from hifi_speaker_aux_feed import PORT, TAG, SpeakerAuxFeed


class Feed(unittest.TestCase):
    def setUp(self):
        fixture=witness.ExactAux()
        fixture.setUp()
        self.rows=[row for row in fixture.graph if row["id"] not in (92,93)]
        self.bus=fixture.graph[0]
        self.owner=Mock(pid=141)
        self.owner.poll.return_value=None
        self.player=Mock(pid=171)
        self.player.poll.return_value=None
        self.graph=Mock()
        self.graph.snapshot.side_effect=lambda: self.rows
        self.on=False
        self.exported=False
        self.feed=SpeakerAuxFeed(self.graph,(self.bus,self.owner),self.player,
                                 speaker_name="explicit-library-speaker",speaker_serial=130,
                                 manifest=Path("/fixture/aux.json"))
        self.link_process=Mock()
        self.link_process.poll.return_value=None

        def create(commands):
            self.assertEqual(len(commands),2)
            self.on=True
            for i,command in enumerate(commands):
                token=command.split(TAG+"=",1)[1].split()[0]
                owned=edge(94+i,10,110+i,30,300+i)
                owned["info"]["props"]={TAG:token}
                self.rows.append(owned)
            return self.link_process
        self.graph.cli.side_effect=create

    @contextmanager
    def export(self,path,port,bus,*,selected_speaker):
        self.assertEqual(selected_speaker, 130)
        self.assertEqual(port,PORT)
        self.assertIs(bus,self.bus)
        self.assertEqual(path,Path("/fixture/aux.json"))
        self.exported=True
        try:
            yield "fixture-epoch"
        finally:
            self.exported=False

    def test_owned_stereo_then_exact_selected_speaker_loss_revokes(self):
        with patch("hifi_speaker_aux_feed.publish_owned_audio_output",self.export), \
             patch("hifi_speaker_aux_feed.stop") as stop:
            self.assertFalse(self.on)
            self.assertFalse(self.exported)
            self.feed.tick(force=True)
            self.assertTrue(self.on and self.exported)
            self.graph.cli.assert_called_once()
            self.feed.tick(force=True)
            self.graph.cli.assert_called_once()
            self.rows=[row for row in self.rows if row["id"]!=30]
            self.feed.tick(force=True)
            self.assertFalse(self.exported)
            stop.assert_called_with(self.link_process)
            self.graph.cli.assert_called_once()

    def test_injected_or_split_stereo_never_exports(self):
        self.rows.append(edge(97,77,770,10,100))
        with patch("hifi_speaker_aux_feed.publish_owned_audio_output",self.export), \
             patch("hifi_speaker_aux_feed.stop"):
            self.feed.tick(force=True)
            self.graph.cli.assert_not_called()
            self.assertFalse(self.exported)

    def test_late_foreign_link_tears_only_owner_link_process(self):
        with patch("hifi_speaker_aux_feed.publish_owned_audio_output",self.export), \
             patch("hifi_speaker_aux_feed.stop") as stop:
            self.feed.tick(force=True)
            self.assertTrue(self.exported)
            other=edge(99,10,110,80,800)
            self.rows.append(other)
            self.feed.tick(force=True)
            self.assertFalse(self.exported)
            self.assertIn(other,self.rows)
            stop.assert_called_with(self.link_process)

    def test_exact_patch_in_preserves_epoch_and_duplicate_revokes(self):
        with patch("hifi_speaker_aux_feed.publish_owned_audio_output",self.export), \
             patch("hifi_speaker_aux_feed.stop"), \
             patch("px6_patch_input.plan",return_value=SimpleNamespace(
                 source=10,target=80,pairs=((110,800),(111,801)))):
            self.feed.tick(force=True)
            token="a"*32
            for i in range(2):
                item=edge(96+i,10,110+i,80,800+i)
                item["info"]["props"]={"post-apollo.px6.patch-in":token}
                self.rows.append(item)
            self.feed.tick(force=True)
            self.assertEqual(self.feed.epoch,"fixture-epoch")
            self.assertTrue(self.exported)
            self.rows.append(edge(99,10,110,81,810))
            self.feed.tick(force=True)
            self.assertFalse(self.exported)


if __name__=="__main__":
    unittest.main()
