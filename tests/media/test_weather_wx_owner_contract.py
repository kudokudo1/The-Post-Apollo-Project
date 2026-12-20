"""Weather patch protocol and direct stereo guard; no actual audio services."""
import json
import os
from pathlib import Path
import re
import socketserver
import stat
import subprocess
import tempfile
import threading
import sys
import unittest
from unittest.mock import Mock, patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts" / "media"))

from hifi_deck_out import CLIENT, LINK, NODE, PORT
from hifi_weather_patch import DirectWxSpeaker, WeatherPatch, WX_DECK_OUT, WX_INPUT, WX_OUTPUT
from hifi_owner_identity import birth_ticks
import hifi_deck_out_lease as lease_client
from dedicated_weather_radio_owner import WeatherRadioController
from headless_mpd import MediaBackendError


class WeatherContract(unittest.TestCase):
    def test_only_exact_two_ports_and_ticket(self):
        mock = Mock()
        mock.status.return_value = {"state":"waiting"}
        exact = {"action":"attach", "ticket":"a"*32,
                 "socket":WX_INPUT, "send":WX_OUTPUT, "strip":WX_INPUT}
        for bad in ({"socket":"receiver:in-2"}, {"strip":"px6:rad-in"}, {"send":"receiver:send-2"},
                    {"ticket":"wrong"}, {"autoplay":True}):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                WeatherPatch.exchange(mock, {**exact, **bad})
        mock.attach.assert_not_called()
        self.assertEqual(WeatherPatch.exchange(mock, exact), {"state":"waiting"})
        mock.attach.assert_called_once_with(WX_INPUT, "a"*32)
        WeatherPatch.exchange(mock, {"action":"release", "ticket":"a"*32})
        mock.release.assert_called_once_with("a"*32)
        mock.renew.assert_not_called()

    def test_exact_owner_mode_and_weather_client_required(self):
        absent=Mock(patch=None)
        for state, args in [(absent, {"client":"weather-radio"}),
                            (Mock(), {"client":"hifi-radio"})]:
            with self.assertRaises(MediaBackendError):
                WeatherRadioController.dispatch(state, "weather_deck_out", args)
        owner=Mock()
        envelope={"client":"weather-radio", "action":"renew", "ticket":"b"*32}
        WeatherRadioController.dispatch(owner, "weather_deck_out", envelope)
        owner.patch.exchange.assert_called_once_with({"action":"renew", "ticket":"b"*32})

    def test_direct_wx_target_pins_both_channels_and_no_receiver_links(self):
        def row(node_id, serial, kind=None):
            return {"id":node_id, "type":kind, "info":{"props":{"object.serial":serial}}}
        bridge=DirectWxSpeaker("/private-fixture")
        sink=row(7,91)
        entries=[row(21,217,PORT),row(22,218,PORT)]
        with patch("hifi_weather_patch.exact_speaker_strip",return_value=(sink,("speaker",))) as select, \
             patch("hifi_weather_patch.ports",return_value={"FL":21,"FR":22}):
            proof, extra, monitor, inputs=bridge.plan(entries,sink)
            self.assertEqual(proof,(("speaker",),((21,217),(22,218))))
            self.assertEqual(extra,[])
            self.assertEqual(monitor,set())
            self.assertEqual(inputs,{21,22})
            select.assert_called_with(entries, bridge.manifest, strip="wx")
            with self.assertRaises(ValueError):
                bridge.plan(entries,row(7,92))
            with self.assertRaises(ValueError):
                bridge.plan(entries[:1],sink)

    def test_exact_stereo_links_and_speaker_loss_tear_down_only_owned_links(self):
        def row(kind, ident, **props):
            return {"type":kind,"id":ident,"info":{"props":props}}
        def node(ident, name, serial, client, sink=True):
            return row(NODE, ident, **{"node.name":name, "object.serial":serial,
                "media.class":"Audio/Sink" if sink else "Stream/Output/Audio", "client.id":client,
                "factory.name":"support.null-audio-sink" if sink else ""})
        def channel(ident, node_id, kind, ch):
            return row(PORT, ident, **{"node.id":node_id,"port.direction":kind,"audio.channel":ch,
                "object.serial":ident+200})
        def link(ident, out, inp, token=""):
            return {"type":LINK,"id":ident,"info":{"output-port-id":out,"input-port-id":inp,
                "props":{"post-apollo.deck-out.link":token}}}
        def process(pid):
            return Mock(pid=pid,poll=Mock(return_value=None))
        bus=node(10,WX_DECK_OUT,101,90)
        wx=node(20,"post-apollo-private-wx",201,91)
        mpd=node(30,WeatherPatch.stream_name,301,92,False)
        initial=[bus,wx,mpd, row(CLIENT,90,**{"pipewire.sec.pid":41}),
            row(CLIENT,92,**{"pipewire.sec.pid":43}),
            channel(11,10,"in","FL"),channel(12,10,"in","FR"),
            channel(21,20,"in","FL"),channel(22,20,"in","FR"),
            channel(31,30,"out","FL"),channel(32,30,"out","FR"),
            link(71,31,11),link(72,32,12),link(73,48,49)]
        graph=Mock()
        routed=[]
        graph.snapshot.side_effect=lambda: initial+routed[:]
        def install(lines):
            self.assertEqual(len(lines),2)
            for index,line in enumerate(lines):
                match=re.fullmatch(r"create-link 30 (3[12]) 20 (2[12]) \{ object.linger=false post-apollo.deck-out.link=([0-9a-f]+) \}",line)
                self.assertIsNotNone(match)
                out,inp,token=match.groups()
                routed.append(link(100+index,int(out),int(inp),token))
            return process(44)
        graph.cli.side_effect=install
        lease=WeatherPatch(graph,bus,process(41),process(43),runtime="/private-fixture")
        selected=[("speaker-serial", 700)]
        with patch("hifi_weather_patch.exact_speaker_strip",side_effect=lambda *_a,**_k:(wx,selected[0])), \
             patch("hifi_weather_patch.ports",return_value={"FL":21,"FR":22}), \
             patch("hifi_deck_out.stop",side_effect=lambda owned: routed.clear() if owned else None):
            lease.attach(WX_INPUT,"a"*32)
            self.assertEqual(lease.status(),{"state":"linked","socket":WX_INPUT})
            self.assertEqual([(entry["info"]["output-port-id"],entry["info"]["input-port-id"]) for entry in routed],
                             [(31,21),(32,22)])
            selected[0]=("speaker-serial", 701)
            lease.tick(force=True)
            self.assertEqual(lease.status(),{"state":"lost","socket":""})
            self.assertEqual(routed,[])
            self.assertEqual(graph.cli.call_count,1)
            self.assertEqual(initial[-1]["id"],73)

    def test_weather_client_protocol_mock_transport_releases_on_shell_eof(self):
        response={"ok":True,"result":{"state":"linked","socket":WX_INPUT}}
        with patch.object(lease_client.sys,"argv",["lease","31:42",WX_INPUT,"--weather"]), \
             patch.object(lease_client.signal,"signal"), patch.object(lease_client.os,"fstat",return_value=Mock(st_mode=stat.S_IFIFO)), \
             patch.object(lease_client.select,"select",side_effect=[([],[],[]),([],[],[]),([lease_client.sys.stdin],[],[])]), \
             patch.object(lease_client,"default_socket",return_value=Path("/faux/owned-hifi.sock")), \
             patch.object(lease_client,"send",return_value=response) as send, patch("builtins.print"):
            self.assertIn(lease_client.main(), (None, 0))
        calls=[call.args for call in send.call_args_list]
        self.assertEqual([args[2]["action"] for args in calls],["attach","renew","release"])
        self.assertEqual({args[0].name for args in calls},{"owned-weather-radio.sock"})
        self.assertEqual({args[1] for args in calls},{"weather_deck_out"})
        self.assertEqual({args[2]["client"] for args in calls},{"weather-radio"})
        self.assertEqual(len({args[2]["ticket"] for args in calls}),1)
        self.assertEqual({call.kwargs["owner_peer"] for call in send.call_args_list},{"31:42"})

    def test_weather_lease_eof_releases_one_exact_ticket(self):
        events=[]
        renewal=threading.Event()
        class Handler(socketserver.StreamRequestHandler):
            def handle(self):
                doc=json.loads(self.rfile.readline())
                args=doc["args"]
                events.append((doc["op"],args))
                if args["action"]=="renew":
                    renewal.set()
                self.wfile.write(json.dumps({"version":1,"ok":True,
                    "result":{"state":"linked","socket":WX_INPUT}}).encode()+b"\n")
        with tempfile.TemporaryDirectory(prefix="wx-lease-fixture.") as dir:
            folder=Path(dir)/"post-apollo-media"
            folder.mkdir(mode=0o700)
            try:
                server = socketserver.UnixStreamServer(str(folder/"owned-weather-radio.sock"),Handler)
            except PermissionError:
                self.skipTest("This disposable runtime refuses Unix sockets")
            with server as host:
                listener=threading.Thread(target=host.serve_forever,daemon=True)
                listener.start()
                pid=os.getpid()
                command=[sys.executable,"-B",str(ROOT/"scripts/media/hifi_deck_out_lease.py"),
                         f"{pid}:{birth_ticks(pid)}",WX_INPUT,"--weather"]
                try:
                    with subprocess.Popen(command,stdin=subprocess.PIPE,stdout=subprocess.PIPE,
                                          env={**os.environ,"XDG_RUNTIME_DIR":dir}) as child:
                        self.assertTrue(renewal.wait(4),events)
                        child.stdin.close()
                        self.assertEqual(child.wait(timeout=3),0)
                    self.assertEqual([args["action"] for _,args in events],["attach","renew","release"])
                    self.assertEqual({op for op,_ in events},{"weather_deck_out"})
                    self.assertEqual({args["client"] for _,args in events},{"weather-radio"})
                    self.assertEqual(len({args["ticket"] for _,args in events}),1)
                    self.assertEqual({key:events[0][1][key] for key in ("socket","send","strip")},
                                     {"socket":WX_INPUT,"send":WX_OUTPUT,"strip":WX_INPUT})
                finally:
                    host.shutdown()
                    listener.join(timeout=2)


if __name__ == "__main__":
    unittest.main()
