"""Exercise production worker link ownership without touching host audio."""
from pathlib import Path
from types import SimpleNamespace
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/audio"))
import px9_rca_owner as route


class OwnedStereo(unittest.TestCase):
    def test_separate_exact_channels_have_separate_lifetimes(self):
        graph = SimpleNamespace(cli=lambda commands: SimpleNamespace(command=commands[0], poll=lambda: None))
        monitor = SimpleNamespace(dest=(43, 442), ready=lambda:True)
        owner = route.RcAudio(graph, {"id":33}, None, monitor, 888, 22)
        owner.inspect = lambda: ({"left":101,"right":102}, {"left":201,"right":202},
                {row[2]:row[1] for row in owner.active.values()}, {n:n+800 for n in (101,102,201,202)})
        prefix, target = "app-control:empress-out:rca:", "optical:rca:"
        with patch.object(route,"stop") as stop:
            owner.attach("left","white",prefix+"left",target+"left")
            owner.attach("right","red",prefix+"right",target+"right")
            self.assertIn("22 101 33 201",owner.active["left"][-1].command)
            self.assertIn("22 102 33 202",owner.active["right"][-1].command)
            owner.detach("right","other-red")
            self.assertEqual(set(owner.active),{"left","right"})
            owner.detach("right","red")
            self.assertEqual(set(owner.active),{"left"})
            self.assertEqual(stop.call_count,1)
            with self.assertRaises(ValueError):
                owner.attach("right","white",prefix+"right",target+"right")
            with self.assertRaises(ValueError):
                owner.attach("right","red",prefix+"left",target+"right")
            owner.close()
            self.assertEqual(stop.call_count,2)


    def test_weather_source_requires_exact_radio_stream_and_owned_pid(self):
        def item(kind, ident, props):
            return {"type":"PipeWire:Interface:"+kind,"id":ident,"info":{"props":props}}
        proc = item("Client", 3, {"pipewire.sec.pid":456,"application.process.id":456})
        stream = item("Node", 4, {"node.name":route.WEATHER_STREAM,"media.class":"Stream/Output/Audio",
                                 "client.id":3,"object.serial":405})
        ports = [item("Port",id,{"node.id":4,"port.direction":"out","audio.channel":channel})
                 for id,channel in ((50,"FL"),(51,"FR"))]
        snapshot=[proc,stream,*ports]
        with patch.object(route,"owner_pid",return_value="456"):
            self.assertEqual(route.inspect_source(snapshot,"weather",405,"456:789").ports,(50,51))
            with self.assertRaises(ValueError):
                route.inspect_source(snapshot,"empress",405,"456:789")
            with self.assertRaises(ValueError):
                route.inspect_source(snapshot,"weather",405)
            stream["info"]["props"]["node.name"]="a-different-playback-source"
            with self.assertRaises(ValueError):
                route.inspect_source(snapshot,"weather",405,"456:789")
            stream["info"]["props"]["node.name"]=route.WEATHER_STREAM
            proc["info"]["props"]["pipewire.sec.pid"]=890
            with self.assertRaises(ValueError):
                route.inspect_source(snapshot,"weather",405,"456:789")
        with patch.object(route,"owner_pid",return_value=""):
            with self.assertRaises(ValueError):
                route.inspect_source(snapshot,"weather",405,"456:789")

    def test_weather_owner_refuses_empress_seat(self):
        graph=SimpleNamespace(cli=lambda _: self.fail("wrong-source socket may not create a link"))
        owner=route.RcAudio(graph,{"id":33},None,None,888,22,"weather","456:789")
        with self.assertRaises(ValueError):
            owner.attach("left","white","app-control:empress-out:rca:left","optical:rca:left")


if __name__ == "__main__":
    unittest.main()
