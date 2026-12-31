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
    def test_full_ip_tables_routes_and_privacy(self):
        b=self.backend
        b.data["ipv4"]["dhcp-timeout"]=v("i",75)
        def base(family):
            return {"method":"manual","addresses":["192.0.2.9/255.255.255.0","198.51.100.5/24"] if family==4 else ["2001:db8::5/64","2001:db8:1::2/64"],
                    "gateway":"192.0.2.1" if family==4 else "2001:db8::1","dns":["192.0.2.53","198.51.100.53"] if family==4 else ["2001:db8::53"],
                    "ignoreAutoDns":True,"dnsSearch":["lab.example","test.example"],
                    "routes":[{"dest":"203.0.113.0" if family==4 else "2001:db8:2::","prefix":"24" if family==4 else "64","nextHop":"192.0.2.1" if family==4 else "2001:db8::1","metric":"40"}]}
        d4=base(4);d4["dhcpId"]="fixture-client"
        d6=base(6);d6.update(dhcpId="stable-uuid",privacy=2,addrGenMode=1)
        d={"ipv4":d4,"ipv6":d6,"ipv4Options":{"mayFail":False},"ipv6Options":{"mayFail":False}}
        saved=p.execute(b.request("edit",draft=d),b)["profile"]
        self.assertEqual(saved["ipv4"]["addresses"],["192.0.2.9/24","198.51.100.5/24"])
        self.assertEqual(saved["ipv4"]["routes"],d4["routes"])
        self.assertEqual(saved["ipv6"]["routes"],d6["routes"])
        self.assertEqual(saved["ipv6"]["privacy"],2)
        self.assertEqual(saved["ipv6"]["addrGenMode"],1)
        self.assertFalse(saved["ipv4Options"]["mayFail"])
        self.assertEqual(saved["ipv6"]["dhcpId"],"stable-uuid")
        self.assertEqual(p.value(b.data["ipv4"],"dhcp-timeout"),75)
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.data)).verify())
        # Advanced per-route attributes must never be flattened by an
        # unrelated IP edit or an unsupported route-table replacement.
        attrs=p.value(b.data["ipv4"],"route-data")
        raw=[{"dest":v("s",attrs[0]["dest"]),"prefix":v("u",24),"next-hop":v("s","192.0.2.1"),"metric":v("u",40),"table":v("u",100)}]
        b.data["ipv4"]["route-data"]=v("aa{sv}",raw)
        d4.pop("routes")
        p.execute(b.request("edit",draft={"ipv4":d4}),b)
        self.assertEqual(p.value(b.data["ipv4"],"route-data")[0]["table"],100)
        d4["routes"]=[]
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"ipv4":d4}),b)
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

    def test_unobserved_and_ambiguous_vpn_secondary_preserved(self):
        b=self.backend
        missing="01000000-0000-4000-8000-000000000123"
        replacement="01000000-0000-4000-8000-000000000099"
        path2="/org/freedesktop/NetworkManager/Settings/99"
        path3="/org/freedesktop/NetworkManager/Settings/98"
        original_read=b.read
        b.paths=lambda:[PATH,path2,path3]
        b.read=lambda path,active: ({"connection":{"id":v("s","Same VPN"),"uuid":v("s",replacement),"type":v("s","vpn")}},1) if path!=PATH else original_read(path,active)
        self.assertEqual(p.execute({"action":"list","type":"wifi"},b)["vpnProfiles"],[])
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"vpnId":replacement,"confirmVpn":True}}),b)
        b.data["connection"]["secondaries"]=v("as",[missing])
        before=p.encode(b.data)
        for target in ("",replacement):
            with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"general":{"vpnId":target,"confirmVpn":True}}),b)
        self.assertEqual(before,p.encode(b.data))
        p.execute(b.request("edit",draft={"priority":2}),b)
        self.assertEqual(p.value(b.data["connection"],"secondaries"),[missing])

    def test_wifi_link_fields_exact_and_preserved(self):
        b=self.backend
        b.devices=lambda:[{"path":"/device/7","name":"fixture0","managed":True,"permanentMac":"02:12:34:56:78:90","ready":False}]
        before=dict(b.data["802-11-wireless-security"])
        d={"ssid":"Example café","mode":"infrastructure","band":"bg","channel":6,"bssid":"02:AA:BB:CC:DD:EE",
           "interfaceName":"fixture0","macAddress":"02:12:34:56:78:90","clonedMac":"stable-ssid","mtu":1400}
        saved=p.execute(b.request("edit",draft={"link":d}),b)["profile"]
        self.assertEqual(saved["id"],UUID)
        for key,want in d.items():self.assertEqual(saved["link"][key],want)
        self.assertEqual(p.value(b.data["802-11-wireless"],"ssid"),list("Example café".encode()))
        self.assertEqual(p.value(b.data["802-11-wireless"],"assigned-mac-address"),"stable-ssid")
        self.assertEqual(before,b.data["802-11-wireless-security"])
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.data)).verify())
        for bad in ({"ssid":"é"*17},{"band":"a","channel":6},{"channel":0,"band":"bogus"},{"bssid":"01:00:00:00:00:00"},
                    {"interfaceName":"forged","macAddress":""},{"interfaceName":"fixture0"},{"interfaceName":"fixture0","macAddress":"02:00:00:00:00:01"},{"clonedMac":"unsupported"},{"mode":"ap"},{"mtu":65536}):
            raw=p.encode(b.data);n=len(b.calls)
            with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"link":bad}),b)
            self.assertEqual(raw,p.encode(b.data));self.assertEqual(n,len(b.calls))
        cleared=p.execute(b.request("edit",draft={"link":{"band":"","channel":0,"bssid":"","interfaceName":"","macAddress":"","clonedMac":"","mtu":0}}),b)["profile"]
        for key in ("band","bssid","interfaceName","macAddress","clonedMac"):self.assertEqual(cleared["link"][key],"")
        self.assertEqual(cleared["link"]["channel"],0);self.assertEqual(cleared["link"]["mtu"],0)
        self.assertTrue(all(call[0]=="update" for call in b.calls))

    def test_nontext_wifi_ssid_and_legacy_mac_preserved(self):
        b=self.backend;g=b.data["802-11-wireless"];g["ssid"]=v("ay",b"\xfflegacy");g["cloned-mac-address"]=v("ay",bytes.fromhex("021234567890"))
        row=p.execute({"action":"list","type":"wifi"},b)["profiles"][0]
        self.assertFalse(row["link"]["ssidEditable"]);self.assertEqual(row["link"]["clonedMac"],"02:12:34:56:78:90")
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"link":{"ssid":"replacement"}}),b)
        p.execute(b.request("edit",draft={"link":{"mtu":1300}}),b)
        self.assertEqual(p.value(b.data["802-11-wireless"],"ssid"),[255,108,101,103,97,99,121])
        self.assertIn("cloned-mac-address",b.data["802-11-wireless"])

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
        original_link=dict(b.data["bluetooth"])
        b.data["proxy"]={"method":v("i",1),"pac-url":v("s","https://example.invalid/fixture.pac")}
        self.assertTrue(p.execute(b.request("edit",draft={"general":{"metered":1}}),b)["ok"])
        self.assertEqual(b.data["bluetooth"],original_link)
        self.assertEqual(p.value(b.data["proxy"],"pac-url"),"https://example.invalid/fixture.pac")
        with self.assertRaises(p.Refused):p.execute(b.request("edit",draft={"proxy":{"method":0}}),b)
        self.assertTrue(p.execute(b.request("edit",draft={"proxy":{"method":0,"pacUrl":"","pacScript":""}}),b)["ok"])
        self.assertEqual(b.data["bluetooth"],original_link)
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
class EnterpriseBackend(Backend):
    def __init__(self,kind="802-3-ethernet"):
        super().__init__();self.data=profile(kind);self.data["ipv4"]["dns-search"]=v("as",["fixture.test"])
        self.secrets={}
    def update_enterprise(self,path,version,settings):
        self.calls.append(("enterprise",path,version));assert version==self.version
        incoming=p.groups(settings)
        # Simulate NM's non-secret GetSettings projection, preserving old
        # system-owned secret only on a same-method non-secret update.
        previous=p.value(self.data.get("802-1x",{}),"eap",[])
        current=p.value(incoming.get("802-1x",{}),"eap",[])
        if previous!=current:self.secrets={}
        for field in p.EAP_SECRET_FIELDS:
            if field in incoming.get("802-1x",{}):
                self.secrets[field]=incoming["802-1x"].pop(field).unpack()
        if "psk" in incoming.get("802-11-wireless-security",{}):
            self.secrets["psk"]=incoming["802-11-wireless-security"].pop("psk").unpack()
        self.data=incoming;self.version+=1

class WifiSecurityTests(unittest.TestCase):
    def test_all_exact_real_libnm_modes_and_replacements(self):
        b=EnterpriseBackend("802-11-wireless")
        # Exact isolated Update2 witness removes secrets from its readback.
        original=b.update_enterprise
        def update(path,version,variant):
            incoming=p.groups(variant)
            sec=incoming.get(p.WIFI_SEC_GROUP,{})
            if "leap-password" in sec:
                self.assertEqual(sec["leap-password"].unpack(),"fixture-new-secret")
                sec.pop("leap-password")
                variant=p.encode(incoming)
            original(path,version,variant)
        b.update_enterprise=update
        for draft in (
            {"mode":"none","confirmReplace":True},
            {"mode":"owe","confirmReplace":True},
            {"mode":"leap","confirmReplace":True,"identity":"fixture-user","password":"fixture-new-secret"},
            {"mode":"dynamic-wep","confirmReplace":True,"enterprise":{"enabled":True,"method":"md5","identity":"fixture-user","password":"fixture-new-secret"}},
            {"mode":"wpa-eap","confirmReplace":True,"enterprise":{"enabled":True,"method":"pwd","identity":"fixture-user","password":"fixture-new-secret"}},
            {"mode":"wpa-psk","confirmReplace":True,"password":"fixture-new-secret"},
            {"mode":"sae","confirmReplace":True,"password":"fixture-new-secret"},
        ):
            stale=b.request("wifi-security",draft=draft)
            result=p.execute(stale,b)
            self.assertEqual(result["profile"]["securityDetails"]["wifi"]["mode"],draft["mode"])
            self.assertNotIn("fixture-new-secret",str(result))
            self.assertEqual(p.value(b.data["ipv4"],"dns-search"),["fixture.test"])
            self.assertFalse(b.active)
            with self.assertRaises(p.Refused):p.execute(stale,b)
        self.assertEqual(len(b.calls),7)
    def test_refuses_downgrade_without_confirmation_and_agent_owned(self):
        b=EnterpriseBackend("802-11-wireless")
        for draft in ({"mode":"none"},{"mode":"owe","confirmReplace":True,"password":"unused"},{"mode":"sae","confirmReplace":True}):
            with self.assertRaises(p.Refused):p.execute(b.request("wifi-security",draft=draft),b)
        b.data[p.WIFI_SEC_GROUP]["psk-flags"]=v("u",1)
        self.assertFalse(p.wifi_security_summary(b.data)["editable"])
        with self.assertRaises(p.Refused):p.execute(b.request("wifi-security",draft={"mode":"none","confirmReplace":True}),b)
        self.assertEqual(b.calls,[])

class EnterpriseTests(unittest.TestCase):
    def accepted(self,b,d):
        result=p.execute(b.request("enterprise",draft=d),b)
        self.assertTrue(result["ok"]);self.assertNotIn("fixture-new-secret",str(result))
        self.assertNotIn("fixture-key-password",str(result))
        self.assertEqual(p.value(b.data["ipv4"],"dns-search"),["fixture.test"])
        self.assertTrue(NM.SimpleConnection.new_from_dbus(p.encode(b.data)).verify())
        self.assertFalse(b.active)
        return result["profile"]["securityDetails"]["enterprise"]
    def test_password_eap_each_real_libnm(self):
        for kind in ("802-3-ethernet","802-11-wireless"):
            for method in ("md5","pwd","ttls","peap","fast"):
                with self.subTest(kind=kind,method=method):
                    b=EnterpriseBackend(kind)
                    d={"enabled":True,"method":method,"identity":"fixture@example.test","password":"fixture-new-secret"}
                    if kind=="802-11-wireless":d["confirmReplaceSecurity"]=True
                    if method in p.EAP_TUNNELS:
                        d.update(systemCaCerts=True,domainSuffixMatch="radius.example.test",phase2Auth="pap" if method=="ttls" else "mschapv2")
                    if method=="fast":d["fastProvisioning"]="2"
                    if method=="md5" and kind=="802-11-wireless":
                        with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft=d),b)
                        self.assertEqual(b.calls,[]);continue
                    row=self.accepted(b,d)
                    self.assertTrue(row["enabled"]);self.assertEqual(row["method"],method)
                    self.assertEqual(b.secrets,{"password":"fixture-new-secret"})
                    self.assertEqual(p.value(b.data["802-1x"],"eap"),[method])
                    if kind=="802-11-wireless":self.assertEqual(p.value(b.data["802-11-wireless-security"],"key-mgmt"),"wpa-eap")
                    # Same-method identity edit does not fetch or rewrite any secret.
                    row=self.accepted(b,{"enabled":True,"identity":"another@example.test"})
                    self.assertEqual(row["identity"],"another@example.test")
                    self.assertEqual(b.secrets,{"password":"fixture-new-secret"})
                    self.assertNotIn("password",b.data["802-1x"])
    def test_tls_certificates_real_libnm(self):
        import subprocess,tempfile
        with tempfile.TemporaryDirectory(prefix="pa-fictional-eap-certs-") as work:
            ca=pathlib.Path(work)/"certificate.pem";key=pathlib.Path(work)/"key.pem"
            # Fresh fictional certificate/key, no host credentials and no network.
            subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-keyout",str(key),"-out",str(ca),
                "-passout","pass:fixture-key-password","-days","1","-subj","/CN=radius.example.test"],
                stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True,timeout=20)
            for kind in ("802-3-ethernet","802-11-wireless"):
                b=EnterpriseBackend(kind)
                d={"enabled":True,"method":"tls","identity":"fixture@example.test",
                    "caCertPath":str(ca),"domainSuffixMatch":"radius.example.test","clientCertPath":str(ca),
                    "privateKeyPath":str(key),"privateKeyPassword":"fixture-key-password"}
                if kind=="802-11-wireless":d["confirmReplaceSecurity"]=True
                with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={**d,"privateKeyPassword":"wrong"}),b)
                self.assertEqual(b.calls,[])
                row=self.accepted(b,d)
                self.assertTrue(row["clientCertConfigured"] and row["privateKeyConfigured"] and row["caCertConfigured"])
                self.assertNotIn(work,str(row));self.assertEqual(b.secrets,{"private-key-password":"fixture-key-password"})
                for field,path in (("ca-cert",ca),("client-cert",ca),("private-key",key)):
                    self.assertEqual(bytes(p.value(b.data["802-1x"],field)),b"file://"+str(path).encode()+b"\x00")
                self.assertEqual(b.data["802-1x"]["private-key"].get_type_string(),"ay")
                self.accepted(b,{"enabled":True,"identity":"changed@example.test"})
                self.assertEqual(b.secrets["private-key-password"],"fixture-key-password")
                with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={"enabled":True,"privateKeyPath":str(key)}),b)
                self.accepted(b,{"enabled":True,"privateKeyPath":str(key),"privateKeyPassword":"fixture-key-password"})
                self.assertEqual(b.secrets["private-key-password"],"fixture-key-password")
    def test_refuse_unsafe_methods_and_secret_ownership(self):
        b=EnterpriseBackend("802-11-wireless")
        d={"enabled":True,"method":"peap","identity":"fixture","password":"fixture-new-secret",
           "systemCaCerts":True,"domainSuffixMatch":"radius.example.test","phase2Auth":"mschapv2"}
        for bad in (d,{**d,"confirmReplaceSecurity":True,"systemCaCerts":False},
                    {**d,"confirmReplaceSecurity":True,"domainSuffixMatch":""},
                    {**d,"confirmReplaceSecurity":True,"phase2Eap":"tls"},
                    {**d,"confirmReplaceSecurity":True,"method":"fast","fastProvisioning":"1"}):
            with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft=bad),b)
        self.assertEqual(b.calls,[])
        self.accepted(b,{**d,"confirmReplaceSecurity":True})
        b.data["802-1x"]["password-flags"]=v("u",1)
        with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={"enabled":True,"password":"fixture-new-secret"}),b)
        b.data["802-1x"].pop("password-flags")
        with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={"enabled":False,"confirmDisable":True}),b)
        with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={"enabled":True,"method":"pwd","password":"fixture-new-secret"}),b)
        self.assertEqual(len(b.calls),1)
        # Explicit replacement does not silently create an open profile.
        row=self.accepted(b,{"enabled":False,"confirmDisable":True,"replacementSecurity":"wpa-psk","password":"fixture-new-secret"})
        self.assertFalse(row["enabled"]);self.assertEqual(p.value(b.data["802-11-wireless-security"],"key-mgmt"),"wpa-psk")
    def test_advanced_profiles_do_not_export_or_rewrite_key_blobs(self):
        b=EnterpriseBackend()
        b.data["802-1x"]={"eap":v("as",["tls"]),"identity":v("s","fixture"),
            "private-key":v("ay",b"fixture-never-export-key"),"client-cert":v("ay",b"fictional-cert")}
        row=p.execute({"action":"list","type":"ethernet"},b)["profiles"][0]["securityDetails"]["enterprise"]
        self.assertTrue(row["enabled"]);self.assertFalse(row["editable"]);self.assertTrue(row["privateKeyConfigured"])
        self.assertNotIn("fixture-never-export-key",str(row))
        with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={"enabled":True,"identity":"new"}),b)
        self.assertEqual(b.calls,[])
    def test_stale_and_wired_disable(self):
        b=EnterpriseBackend()
        self.accepted(b,{"enabled":True,"method":"md5","identity":"fixture","password":"fixture-new-secret"})
        stale=b.request("enterprise",draft={"enabled":True,"identity":"stale"})
        self.accepted(b,{"enabled":True,"identity":"current"})
        with self.assertRaises(p.Refused):p.execute(stale,b)
        with self.assertRaises(p.Refused):p.execute(b.request("enterprise",draft={"enabled":False}),b)
        self.assertFalse(self.accepted(b,{"enabled":False,"confirmDisable":True})["enabled"])
        self.assertEqual(b.calls,[("enterprise",PATH,42),("enterprise",PATH,43),("enterprise",PATH,44)])

if __name__=="__main__": unittest.main()
