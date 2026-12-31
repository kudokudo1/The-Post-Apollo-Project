import copy
import pathlib
import sys
import unittest
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[2]/"scripts/network"))
import wifi_profiles as p
from gi.repository import GLib, NM

PATH="/org/freedesktop/NetworkManager/Settings/23"
UUID="01000000-0000-4000-8000-000000000001"
def v(t,value): return GLib.Variant(t,value)
def profile(kind="802-11-wireless"):
    result={"connection":{"id":v("s","Synthetic lab"),"uuid":v("s",UUID),"type":v("s",kind),"autoconnect":v("b",True)},
            "ipv4":{"method":v("s","auto")},"ipv6":{"method":v("s","auto")}}
    if kind=="802-11-wireless":
        result["802-11-wireless"]={"ssid":v("ay",b"Synthetic lab"),"mode":v("s","infrastructure"),"hidden":v("b",True)}
        result["802-11-wireless-security"]={"key-mgmt":v("s","wpa-psk")}
    elif kind=="802-3-ethernet": result["802-3-ethernet"]={}
    elif kind=="bluetooth": result["bluetooth"]={"bdaddr":v("ay",bytes([2,1,2,3,4,5])),"type":v("s","panu")}
    return result

class Backend:
    owner=":1.23"
    def __init__(self):
        self.data=profile();self.version=42;self.active=False;self.removed=False;self.calls=[];self.deviceReady=True;self.hiddenSecretWitness=False
    def paths(self): return [] if self.removed else [PATH]
    def devices(self): return [{"path":"/org/freedesktop/NetworkManager/Devices/7","name":"fixture","ready":self.deviceReady,"active":self.active}]
    def add(self,settings):
        self.calls.append(("add",));self.data=p.groups(settings);self.data.get("802-11-wireless-security",{}).pop("psk",None);self.version=1
        return PATH
    def add_activate(self,settings,device):
        self.hiddenSecretWitness=p.value(p.groups(settings).get("802-11-wireless-security",{}),"psk")=="fixture-correct"
        self.add(settings);self.active=True;self.calls.append(("activate",device));return PATH,"/active"
    def activate(self,path,device):
        self.calls.append(("activate",device));self.active=True;return "/active"
    def disconnect(self,path): self.calls.append(("disconnect",path));self.active=False;return "PROFILE NO LONGER ACTIVE // NETWORKMANAGER READBACK"
    def connection_state(self,path): return "CONNECTED // NETWORKMANAGER READBACK"
    def active_paths(self): return {PATH} if self.active else set()
    def read(self,path,active): return p.groups(p.encode(self.data)),self.version
    def update(self,path,version,settings):
        self.calls.append(("update",path,version));assert version==self.version
        self.data=p.groups(settings);self.version+=1
        if "psk" in self.data.get("802-11-wireless-security",{}):
            self.hiddenSecretWitness=self.data["802-11-wireless-security"].pop("psk").unpack()=="fixture-correct"
    def delete(self,path): self.calls.append(("delete",path));self.removed=True
    def request(self,action,**kw): return {"action":action,"owner":self.owner,"path":PATH,"id":UUID,"version":str(self.version),**kw}

class Tests(unittest.TestCase):
    def setUp(self): self.backend=Backend()
    def test_list_and_edit_clone(self):
        b=self.backend;rows=p.execute({"action":"list","type":"wifi"},b)["profiles"]
        self.assertEqual(rows[0]["security"],"wpa-psk")
        self.assertTrue(rows[0]["hidden"])
        self.assertFalse("psk" in rows[0])
        d={"name":"Renamed synthetic lab","autoconnect":False,"priority":-15}
        result=p.execute(b.request("edit",draft=d),b)["profile"]
        self.assertEqual(result["name"],"Renamed synthetic lab");self.assertEqual(result["priority"],-15);self.assertFalse(result["autoconnect"])
        self.assertEqual(b.data["802-11-wireless-security"]["key-mgmt"].unpack(),"wpa-psk")
        self.assertNotIn("psk",b.data["802-11-wireless-security"])
        self.assertEqual(b.calls,[("update",PATH,42)])
    def test_static_ip_and_dns(self):
        b=self.backend
        d={"ipv4":{"method":"manual","addresses":["192.0.2.9/24"],"gateway":"192.0.2.1","dns":["192.0.2.53"],"ignoreAutoDns":True},
           "ipv6":{"method":"manual","addresses":["2001:db8::5/64"],"gateway":"2001:db8::1","dns":["2001:db8::53"],"ignoreAutoDns":True}}
        result=p.execute(b.request("edit",draft=d),b)["profile"]
        self.assertEqual(result["ipv4"]["addresses"],["192.0.2.9/24"])
        self.assertEqual(result["ipv6"]["dns"],["2001:db8::53"])
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.data)).verify())
    def test_stale_and_active_delete(self):
        b=self.backend;req=b.request("delete",confirmed=True);b.version+=1
        with self.assertRaises(p.Refused): p.execute(req,b)
        b.active=True
        with self.assertRaises(p.Refused): p.execute(b.request("delete",confirmed=True),b)
        b.active=False
        with self.assertRaises(p.Refused): p.execute(b.request("delete",confirmed=False),b)
        self.assertEqual(b.calls,[])
        self.assertTrue(p.execute(b.request("delete",confirmed=True),b)["ok"])
        self.assertEqual(b.calls,[("delete",PATH)])
    def test_refuse_invalid_static(self):
        b=self.backend
        with self.assertRaises(p.Refused):
            p.execute(b.request("edit",draft={"ipv4":{"method":"manual","addresses":["2001:db8::5/64"],"gateway":"","dns":[],"ignoreAutoDns":False}}),b)
        self.assertEqual(b.calls,[])
    def test_password_and_disconnect(self):
        b=self.backend;b.active=True
        request=b.request("password",password="fixture-correct")
        b.data["802-11-wireless-security"]["psk-flags"]=v("u",1)
        with self.assertRaises(p.Refused):p.execute(request,b)
        b.data["802-11-wireless-security"]["psk-flags"]=v("u",0)
        result=p.execute(request,b)
        self.assertTrue(b.hiddenSecretWitness and result["profile"]["active"])
        self.assertNotIn("fixture-correct",str(result))
        self.assertTrue(p.execute(b.request("disconnect",confirmed=True),b)["ok"])
        self.assertFalse(b.active)
    def test_hidden_and_activate(self):
        b=self.backend
        req={"action":"create-hidden","owner":b.owner,"device":"/org/freedesktop/NetworkManager/Devices/7","ssid":"Hidden Lab","security":"wpa-psk","password":"fixture-correct","connect":True}
        b.deviceReady=False
        with self.assertRaises(p.Refused):p.execute(req,b)
        b.deviceReady=True;req["password"]="short"
        with self.assertRaises(p.Refused):p.execute(req,b)
        req["password"]="fixture-correct"
        result=p.execute(req,b)
        self.assertTrue(result["profile"]["hidden"] and result["profile"]["active"] and b.hiddenSecretWitness)
        self.assertNotIn("fixture-correct",str(result));self.assertEqual(b.calls,[("add",),("activate",req["device"])])
        b.active=False
        row=result["profile"];request={"action":"activate","id":row["id"],"version":row["version"],"path":row["path"],"owner":row["owner"],"device":req["device"]}
        self.assertTrue(p.execute(request,b)["profile"]["active"])
    def test_hidden_profile_save_only(self):
        b=self.backend
        req={"action":"create-hidden","owner":b.owner,"device":"","ssid":"Hidden Open","security":"open","password":"","connect":False}
        result=p.execute(req,b)["profile"]
        self.assertFalse(result["active"]);self.assertFalse(result["autoconnect"]);self.assertEqual(b.calls,[("add",)])
        with self.assertRaises(p.Refused):p.execute(req,b)
    def test_ethernet(self):
        b=self.backend;b.data=profile("802-3-ethernet")
        self.assertEqual(len(p.execute({"action":"list","type":"ethernet"},b)["profiles"]),1)
        self.assertTrue(p.execute(b.request("edit",draft={"priority":8}),b)["ok"])
    def test_general_permissions_zone_and_metered(self):
        b=self.backend
        b.firewall_zones=lambda:["home","work"]
        c=b.data["connection"]
        c["permissions"]=v("as",[p.local_permission()])
        old=b.request("edit",draft={"general":{"allUsers":True}})
        with self.assertRaises(p.Refused):p.execute(old,b)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"zone":"home"}}),b)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"zone":"forged","confirmZone":True}}),b)
        result=p.execute(b.request("edit",draft={"general":{"allUsers":True,"confirmAllUsers":True,"zone":"home","confirmZone":True,"metered":1,"autoconnectRetries":3}}),b)["profile"]
        self.assertEqual(result["general"],{"allUsers":True,"allUsersEditable":True,"vpnEnabled":False,"vpnId":"","vpnEditable":True,"vpnCount":0,"zone":"home","metered":1,"autoconnectRetries":3})
        self.assertEqual(b.data["connection"]["metered"].get_type_string(),"i")
        p.execute(b.request("edit",draft={"general":{"allUsers":False,"zone":"","confirmZone":True,"metered":2}}),b)
        self.assertEqual(p.value(b.data["connection"],"permissions"),[p.local_permission()])
        self.assertNotIn("zone",b.data["connection"])
        b.data["connection"]["permissions"]=v("as",["user:synthetic-other:",p.local_permission()])
        b.data["connection"]["secondaries"]=v("as",["01000000-0000-4000-8000-000000000002","01000000-0000-4000-8000-000000000003"])
        before=p.encode(b.data)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"allUsers":True,"confirmAllUsers":True}}),b)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"vpnId":""}}),b)
        self.assertEqual(before,p.encode(b.data))
        p.execute(b.request("edit",draft={"general":{"metered":0}}),b)
        self.assertEqual(p.value(b.data["connection"],"permissions"),["user:synthetic-other:",p.local_permission()])
        self.assertEqual(len(p.value(b.data["connection"],"secondaries")),2)

    def test_saved_vpn_inventory_and_exact_secondary(self):
        b=self.backend
        vpn_path="/org/freedesktop/NetworkManager/Settings/99"
        vpn_id="01000000-0000-4000-8000-000000000099"
        original_read=b.read
        b.paths=lambda:[PATH,vpn_path]
        b.read=lambda path,active: ({"connection":{"id":v("s","Synthetic VPN"),"uuid":v("s",vpn_id),"type":v("s","vpn")}},1) if path==vpn_path else original_read(path,active)
        inventory=p.execute({"action":"list","type":"wifi"},b)
        self.assertEqual(inventory["vpnProfiles"],[{"id":vpn_id,"name":"Synthetic VPN"}])
        self.assertEqual(len(inventory["profiles"]),1)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"vpnId":vpn_id}}),b)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"vpnId":"01000000-0000-4000-8000-000000000123","confirmVpn":True}}),b)
        saved=p.execute(b.request("edit",draft={"general":{"vpnId":vpn_id,"confirmVpn":True}}),b)["profile"]
        self.assertEqual(saved["general"]["vpnId"],vpn_id)
        self.assertTrue(saved["general"]["vpnEnabled"])
        self.assertFalse(p.execute(b.request("edit",draft={"general":{"vpnId":""}}),b)["profile"]["general"]["vpnEnabled"])

    def test_type_proxy_and_ip_options_preserve_other_properties(self):
        b=self.backend
        b.data["ipv4"]["dns-search"]=v("as",["example.test"])
        b.data["802-11-wireless"]["band"]=v("s","a")
        saved=p.execute(b.request("edit",draft={"link":{"hidden":False,"mtu":1400},"proxy":{"method":1,"browserOnly":True,"pacUrl":"https://example.test/proxy.pac"},"ipv4Options":{"neverDefault":True,"routeMetric":44}}),b)["profile"]
        self.assertEqual(saved["link"]["mtu"],1400)
        self.assertFalse(saved["hidden"])
        self.assertEqual(saved["link"]["band"],"a")
        self.assertEqual(saved["proxy"]["pacUrl"],"https://example.test/proxy.pac")
        self.assertTrue(saved["ipv4Options"]["neverDefault"])
        self.assertEqual(saved["ipv4Options"]["routeMetric"],44)
        self.assertEqual(p.value(b.data["ipv4"],"dns-search"),["example.test"])
        self.assertEqual(p.value(b.data["802-11-wireless-security"],"key-mgmt"),"wpa-psk")
        self.assertNotIn("psk",b.data["802-11-wireless-security"])
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"proxy":{"pacUrl":"https://user:pass@example.test/private"}}),b)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"link":{"speed":100}}),b)
        b.data["proxy"]["pac-script"]=v("s","function FindProxyForURL(url,host){return 'DIRECT';}")
        read=p.execute({"action":"list","type":"wifi"},b)["profiles"][0]
        self.assertTrue(read["proxy"]["editable"] and read["proxy"]["pacScriptEditable"])
        self.assertTrue(read["proxy"]["pacScriptConfigured"])
        self.assertNotIn("FindProxyForURL",str(read))
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"proxy":{"method":0}}),b)
        p.execute(b.request("edit",draft={"priority":22}),b)
        self.assertIn("FindProxyForURL",p.value(b.data["proxy"],"pac-script"))

    def test_ethernet_dcb_and_bluetooth(self):
        b=self.backend;b.data=profile("802-3-ethernet")
        saved=p.execute(b.request("edit",draft={"link":{"mtu":1500,"autoNegotiate":True},"dcb":{"app-fcoe-flags":1,"app-fcoe-priority":3}}),b)["profile"]
        self.assertEqual(saved["link"]["mtu"],1500)
        self.assertTrue(saved["link"]["autoNegotiate"])
        self.assertTrue(saved["dcb"]["configured"])
        self.assertEqual(saved["dcb"]["fields"]["app-fcoe-priority"],3)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"dcb":{"priority-group-id":[8]*8}}),b)
        b.data=profile("bluetooth")
        row=p.execute({"action":"list","type":"bluetooth"},b)["profiles"][0]
        self.assertEqual(row["link"]["deviceAddress"],"02:01:02:03:04:05")
        self.assertEqual(row["link"]["networkType"],"panu")
        self.assertFalse(row["dcb"]["applicable"])
        self.assertFalse(row["securityDetails"]["applicable"])
        self.assertTrue(p.execute(b.request("edit",draft={"general":{"metered":1}}),b)["ok"])
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"dcb":{"app-fcoe-flags":1}}),b)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"link":{"mtu":1400}}),b)
    def test_full_dcb_master_rows_native_and_reset(self):
        b=self.backend;b.data=profile("802-3-ethernet")
        b.data["802-3-ethernet"]["mtu"]=v("u",1470)
        b.data["ipv4"]["dns-search"]=v("as",["synthetic.test"])
        row=p.execute({"action":"list","type":"ethernet"},b)["profiles"][0]["dcb"]
        self.assertFalse(row["enabled"])
        self.assertEqual(row["fields"]["priority-flow-control"],[0]*8)
        self.assertEqual(row["fields"]["app-iscsi-priority"],-1)
        row=p.execute(b.request("edit",draft={"dcb":{"enabled":True}}),b)["profile"]["dcb"]
        self.assertTrue(row["enabled"])
        data={"app-fcoe-flags":7,"app-fcoe-priority":3,"app-fcoe-mode":"vn2vn","app-iscsi-flags":3,"app-iscsi-priority":5,
              "app-fip-flags":5,"app-fip-priority":6,"priority-flow-control-flags":7,"priority-flow-control":[1,0,1,0,0,1,0,1],
              "priority-group-flags":3,"priority-group-id":[0,0,0,0,1,1,1,1],"priority-group-bandwidth":[60,40,0,0,0,0,0,0],
              "priority-bandwidth":[25]*8,"priority-strict-bandwidth":[0,0,1,0,0,0,0,1],"priority-traffic-class":[0,1,2,3,4,5,6,7]}
        row=p.execute(b.request("edit",draft={"dcb":data}),b)["profile"]["dcb"]
        self.assertEqual(row["fields"],data)
        c=NM.SimpleConnection.new_from_dbus(p.encode(b.data))
        self.assertTrue(c.verify());native=c.get_setting_dcb()
        self.assertEqual(int(native.get_app_fcoe_flags()),7)
        self.assertEqual(native.get_app_iscsi_priority(),5)
        self.assertEqual([native.get_priority_group_id(i) for i in range(8)],data["priority-group-id"])
        self.assertEqual([native.get_priority_group_bandwidth(i) for i in range(8)],data["priority-group-bandwidth"])
        self.assertEqual([native.get_priority_bandwidth(i) for i in range(8)],data["priority-bandwidth"])
        self.assertEqual([int(native.get_priority_flow_control(i)) for i in range(8)],data["priority-flow-control"])
        self.assertEqual([native.get_priority_traffic_class(i) for i in range(8)],data["priority-traffic-class"])
        # Row-off clears only dependent values required by libnm.
        row=p.execute(b.request("edit",draft={"dcb":{"app-iscsi-flags":0,"priority-flow-control-flags":0}}),b)["profile"]["dcb"]
        self.assertEqual(row["fields"]["app-iscsi-priority"],-1)
        self.assertEqual(row["fields"]["priority-flow-control"],[0]*8)
        self.assertEqual(row["fields"]["app-fcoe-mode"],"vn2vn")
        self.assertEqual(row["fields"]["priority-group-bandwidth"],data["priority-group-bandwidth"])
        row=p.execute(b.request("edit",draft={"dcb":{"priority-group-flags":0}}),b)["profile"]["dcb"]
        for key in p.DCB_ROW_DEPENDENTS["priority-group-flags"]:self.assertEqual(row["fields"][key],[0]*8)
        self.assertEqual(row["fields"]["app-fip-priority"],6)
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.data)).verify())
        row=p.execute(b.request("edit",draft={"dcb":{"enabled":False}}),b)["profile"]["dcb"]
        self.assertFalse(row["enabled"]);self.assertNotIn("dcb",b.data)
        self.assertEqual(p.value(b.data["802-3-ethernet"],"mtu"),1470)
        self.assertEqual(p.value(b.data["ipv4"],"dns-search"),["synthetic.test"])

    def test_dcb_malformed_and_mismatched_readback(self):
        b=self.backend;b.data=profile("802-3-ethernet")
        drafts=({"enabled":False,"app-fcoe-flags":1},{"enabled":1},{"app-fcoe-flags":2},{"app-fcoe-flags":4},
                {"app-fcoe-priority":3},{"app-fip-flags":1,"app-fip-priority":8},
                {"app-fip-flags":0,"app-fip-priority":2},{"priority-flow-control-flags":1,"priority-flow-control":[1]*7},
                {"priority-flow-control-flags":1,"priority-flow-control":[True]*8},{"priority-flow-control":[1]*8},
                {"priority-group-flags":1},{"priority-group-flags":1,"priority-group-bandwidth":[100,0,0,0,0,0,0,0],"priority-bandwidth":[25,0,0,0,0,0,0,0]},
                {"priority-group-id":[8]*8},{"app-fcoe-mode":"unknown"})
        for d in drafts:
            with self.subTest(d=d),self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"dcb":d}),b)
        self.assertEqual(b.calls,[]);self.assertNotIn("dcb",b.data)
        # Exact readback must witness the entire DCB projection including
        # implicit dependent resets, even if the accepted version advanced.
        p.execute(b.request("edit",draft={"dcb":{"app-fcoe-flags":1,"app-fcoe-priority":3}}),b)
        update=b.update
        def invalid_readback(path,version,settings):
            update(path,version,settings)
            b.data["dcb"]["app-fcoe-priority"]=v("i",3)
        b.update=invalid_readback
        with self.assertRaisesRegex(p.Refused,"DCB READBACK"):p.execute(b.request("edit",draft={"dcb":{"app-fcoe-flags":0}}),b)
    def test_explicit_pac_source_read_partial_edit_and_clear(self):
        b=self.backend
        source='// synthetic π note\r\nfunction FindProxyForURL(url, host) {\nreturn "DIRECT";\n}\n'
        b.data["proxy"]={"method":v("i",1),"pac-script":v("s",source),"pac-url":v("s","https://fixture.invalid/config.pac")}
        inventory=p.execute({"action":"list","type":"wifi"},b)
        self.assertTrue(inventory["profiles"][0]["proxy"]["pacScriptConfigured"])
        self.assertNotIn("FindProxyForURL",str(inventory))
        read=p.execute(b.request("read-proxy"),b)["proxyDetails"]
        self.assertEqual(read["pacScript"],source)
        self.assertEqual(read["id"],UUID)
        self.assertEqual(read["version"],"42")
        self.assertEqual(b.calls,[])
        stale=b.request("read-proxy");b.version+=1
        with self.assertRaises(p.Refused):p.execute(stale,b)
        # Unrelated proxy changes preserve complete source and URL.
        saved=p.execute(b.request("edit",draft={"proxy":{"browserOnly":True}}),b)
        self.assertNotIn("FindProxyForURL",str(saved))
        self.assertEqual(p.value(b.data["proxy"],"pac-script"),source)
        self.assertEqual(p.value(b.data["proxy"],"pac-url"),"https://fixture.invalid/config.pac")
        changed=source.replace("DIRECT","PROXY fixture.invalid:8080; DIRECT")
        saved=p.execute(b.request("edit",draft={"proxy":{"pacScript":changed}}),b)
        self.assertTrue(saved["profile"]["proxy"]["pacScriptConfigured"])
        self.assertNotIn("FindProxyForURL",str(saved))
        self.assertEqual(p.execute(b.request("read-proxy"),b)["proxyDetails"]["pacScript"],changed)
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"proxy":{"method":0}}),b)
        cleared=p.execute(b.request("edit",draft={"proxy":{"method":0,"pacScript":"","pacUrl":""}}),b)["profile"]
        self.assertFalse(cleared["proxy"]["pacScriptConfigured"])
        self.assertNotIn("pac-script",b.data["proxy"]);self.assertNotIn("pac-url",b.data["proxy"])
        self.assertEqual(p.execute(b.request("read-proxy"),b)["proxyDetails"]["pacScript"],"")

    def test_pac_native_byte_boundary_and_opaque_url(self):
        b=self.backend
        base='function FindProxyForURL(u,h){return "DIRECT";}\n//'
        maximal=base+"x"*(p.MAX_PAC_SCRIPT-len(base.encode()))
        b.data["proxy"]={"method":v("i",1),"pac-url":v("s","file:///synthetic/private.pac")}
        row=p.execute({"action":"list","type":"wifi"},b)["profiles"][0]["proxy"]
        self.assertFalse(row["pacUrlEditable"]);self.assertTrue(row["pacUrlConfigured"])
        self.assertNotIn("file://",str(row))
        saved=p.execute(b.request("edit",draft={"proxy":{"pacScript":maximal}}),b)
        self.assertTrue(saved["profile"]["proxy"]["pacScriptConfigured"])
        self.assertEqual(p.value(b.data["proxy"],"pac-url"),"file:///synthetic/private.pac")
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.data)).verify())
        self.assertEqual(p.execute(b.request("read-proxy"),b)["proxyDetails"]["pacScript"],maximal)
        for bad in (maximal+"x",base+"\x00", "not PAC",None,True):
            with self.subTest(kind=type(bad).__name__),self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"proxy":{"pacScript":bad}}),b)
        self.assertEqual(p.value(b.data["proxy"],"pac-script"),maximal)
        # An oversized existing source is never truncated into a read response.
        b.data["proxy"]["pac-script"]=v("s",maximal+"x")
        details=p.execute(b.request("read-proxy"),b)["proxyDetails"]
        self.assertTrue(details["pacScriptConfigured"]);self.assertFalse(details["pacScriptEditable"]);self.assertIsNone(details["pacScript"])
if __name__=="__main__": unittest.main()
