"""Actual native Team profile serialization; legacy runtime deliberately never launched."""
import json,tempfile,pathlib,unittest
from test_bridge_profile import p,v,Backend,PATH,PORT,DEV,MAC,bridge
from gi.repository import NM
import team_profile as t
from team_json_picker import read_json

def team():
    s=bridge();s["connection"]["type"]=v("s","team");s["connection"]["interface-name"]=v("s","team-fixture");s.pop("bridge")
    s["team"]={"config":v("s",'{"runner":{"name":"lacp","extra_unknown":42},"link_watch":{"name":"ethtool","delay_down":50,"future":true},"future":{"retain":[1,2]}}')}
    return s
class TeamBackend(Backend):
    def __init__(self):super().__init__();self.rows[PATH]=(team(),42)

class Tests(unittest.TestCase):
    def test_native_structured_edit_preserves_unknown(self):
        b=TeamBackend();row=p.execute({"action":"list","type":"team"},b)["profiles"][0];self.assertTrue(row["link"]["structuredEditable"]);self.assertNotIn("config",row["link"])
        draft={"interfaceName":"team-test","mtu":1600,"notifyPeersCount":3,"notifyPeersInterval":20,"mcastRejoinCount":2,"mcastRejoinInterval":30,"hwaddr":"02:AA:BB:CC:DD:91","runner":"lacp","active":False,"fastRate":True,"sysPrio":100,"minPorts":2,"aggPolicy":"bandwidth","txHash":["eth","ipv4","tcp"],"txBalancer":"basic","txBalancerInterval":100,"watcher":{"name":"ethtool","delay_up":25}}
        row=p.execute(b.req("edit",draft={"link":draft}),b)["profile"];raw=t.config_source(b.rows[PATH][0]);data=json.loads(raw)
        self.assertEqual(data["future"],{"retain":[1,2]});self.assertEqual(data["runner"]["extra_unknown"],42);self.assertEqual(data["link_watch"]["future"],True);self.assertEqual(data["link_watch"]["delay_down"],50)
        self.assertEqual(row["link"]["txHash"],["eth","ipv4","tcp"]);self.assertEqual(row["link"]["watcher"]["delay_up"],25);self.assertEqual(p.execute(b.req("read-team-config"),b)["teamConfig"]["raw"],raw)
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.rows[PATH][0])).verify());self.assertEqual(b.calls,[("blocked-update",PATH)])
    def test_raw_and_multiple_watchers_actual(self):
        b=TeamBackend();raw=' {"runner":{"name":"activebackup","hwaddr_policy":"by_active"},"link_watch":[{"name":"arp_ping","target_host":"192.0.2.1","source_host":"192.0.2.2","interval":1000,"init_wait":100,"missed_max":3,"validate_active":true,"validate_inactive":false,"send_always":true},{"name":"nsna_ping","target_host":"2001:db8::1","interval":500,"missed_max":3}],"future":true} '
        row=p.execute(b.req("edit",draft={"link":{"rawConfig":raw}}),b)["profile"];self.assertEqual(t.config_source(b.rows[PATH][0]),raw);self.assertFalse(row["link"]["watcherEditable"]);self.assertEqual(row["link"]["watcherCount"],2);self.assertEqual(row["link"]["hwaddrPolicy"],"by_active")
        for invalid in ('{"runner":{"name":"invalid"}}','{"runner":{"name":"lacp","name":"broadcast"}}','{"link_watch":{"name":"arp_ping","target_host":"2001:db8::1"}}','[]'):
            with self.assertRaises(p.Refused):p.execute(b.req("edit",draft={"link":{"rawConfig":invalid}}),b)
        with self.assertRaises(p.Refused):p.execute(b.req("edit",draft={"link":{"watcher":{"name":"ethtool"}}}),b)
        self.assertEqual(len(b.calls),1)
    def test_controller_port_and_exact_readback(self):
        b=TeamBackend();added=b.member("add",b.add_draft());port=added["profile"]["members"][0];self.assertEqual(p.value(b.rows[PORT][0]["connection"],"port-type"),"team");self.assertIn("team-port",b.rows[PORT][0]);self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.rows[PORT][0])).verify())
        r=b.member("edit",{"name":"Team test port","mtu":1600},port)["profile"]["members"][0];b.member("detach",{"confirmed":True},r);self.assertNotIn("team-port",b.rows[PORT][0]);self.assertIn(PORT,b.rows)
    def test_local_file_import_exact_and_refuses_duplicate(self):
        with tempfile.TemporaryDirectory() as folder:
            pth=pathlib.Path(folder)/"test.json";raw=' {"runner":{"name":"broadcast"}}\n';pth.write_text(raw);self.assertEqual(read_json(str(pth))["raw"],raw)
            pth.write_text('{"x":1,"x":2}');self.assertRaises(ValueError,read_json,str(pth))
            pth.write_text('{"x":"'+'a'*8192+'"}');self.assertRaises(ValueError,read_json,str(pth))
if __name__=="__main__":unittest.main()
