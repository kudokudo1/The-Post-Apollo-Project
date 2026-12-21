"""No host graph; synthetic graph records with explicit ownership witnesses."""
from dataclasses import replace
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from hifi_speaker_aux_policy import BUS_NAME, PORT, Pin, Witness, plan_aux
from hifi_deck_out import CLIENT, LINK, NODE, PORT as GRAPH_PORT, STREAM


def object_row(kind, key, **values):
    return {"type":kind,"id":key, "info":{"props":values}}


def node(key, name, role, **extra):
    return object_row(NODE,key,**{"node.name":name,"media.class":role,
                                "object.serial":key+100,**extra})


def track_port(key,owner,direction,channel,monitor=False):
    return object_row(GRAPH_PORT,key,**{"node.id":owner,"port.direction":direction,
                                      "audio.channel":channel,"port.monitor":monitor})


def edge(key,node_a,port_a,node_b,port_b):
    return {"type": LINK, "id": key, "info": {
        "output-node-id": node_a,"output-port-id":port_a,
        "input-node-id":node_b,"input-port-id":port_b,
    }}


class ExactAux(unittest.TestCase):
    def setUp(self):
        self.bus=Pin(10,110,BUS_NAME)
        self.player=Pin(20,120,STREAM)
        self.speaker=Pin(30,130,"explicit-library-speaker")
        self.target=Pin(40,140,"explicit-distinct-px6-input")
        self.witness=Witness(self.bus,141,self.player,171,self.speaker)
        self.graph = [
            node(10,BUS_NAME,"Audio/Sink",**{"client.id":1,"node.virtual":True,
                                            "factory.name":"support.null-audio-sink"}),
            node(20,STREAM,"Stream/Output/Audio",**{"client.id":2}),
            node(30,self.speaker.name,"Audio/Sink"),
            node(40,self.target.name,"Audio/Sink"),
            object_row(CLIENT,1,**{"pipewire.sec.pid":141}),
            object_row(CLIENT,2,**{"pipewire.sec.pid":171}),
            edge(90,20,200,10,100),edge(91,20,201,10,101),
            edge(92,10,110,30,300),edge(93,10,111,30,301),
        ]
        for j,ch in enumerate(("FL","FR")):
            self.graph.extend([track_port(100+j,10,"in",ch),track_port(110+j,10,"out",ch,True),
                               track_port(200+j,20,"out",ch),track_port(300+j,30,"in",ch),
                               track_port(400+j,40,"in",ch)])

    def valid(self):
        return plan_aux(self.graph,self.witness,self.target)

    def test_only_dedicated_stereo_pre_fanout_enables_aux(self):
        before=repr(self.graph)
        out=self.valid()
        self.assertEqual(out.pairs,((110,400),(111,401)))
        self.assertEqual(out.existing_speaker,self.speaker)
        self.assertEqual(out.source,self.bus)
        self.assertEqual(repr(self.graph),before)
        self.assertEqual(PORT,"hifi:speaker-aux")

    def test_default_or_existing_deck_out_cannot_masquerade_as_source(self):
        for name in ("alsa_output.system_default","post-apollo-hifi-deck-out"):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError,"dedicated Library"):
                plan_aux(self.graph,replace(self.witness,bus=replace(self.bus,name=name)),self.target)

    def test_changed_source_future_route_and_foreign_mix_refused(self):
        for bad in [replace(self.witness,player_pid=999),
                    replace(self.witness,speaker=replace(self.speaker,serial=999))]:
            with self.assertRaises(ValueError):
                plan_aux(self.graph,bad,self.target)
        self.graph.append(edge(99,55,550,10,100))
        with self.assertRaisesRegex(ValueError,"mixed"):
            self.valid()

    def test_missing_or_duplicate_exact_link_refused(self):
        original=self.graph.pop(8)
        with self.assertRaisesRegex(ValueError,"speaker route"):
            self.valid()
        self.graph.append(original)
        self.graph.append(edge(97,10,110,30,300))
        with self.assertRaisesRegex(ValueError,"speaker route"):
            self.valid()

    def test_feedback_duplicate_speaker_and_occupied_target_refused(self):
        with self.assertRaisesRegex(ValueError,"duplicate"):
            plan_aux(self.graph,self.witness,self.speaker)
        self.graph.append(edge(98,40,410,30,302))
        with self.assertRaisesRegex(ValueError,"double"):
            self.valid()
        self.graph.pop()
        self.graph.append(edge(99,55,550,40,400))
        with self.assertRaisesRegex(ValueError,"already has a source"):
            self.valid()

    def test_gate_cannot_be_armed_by_just_materializing_a_port(self):
        with self.assertRaisesRegex(ValueError,"explicit"):
            plan_aux(self.graph,self.witness,None)
        with self.assertRaisesRegex(ValueError,"explicit"):
            plan_aux(self.graph,None,self.target)


if __name__ == "__main__":
    unittest.main()
