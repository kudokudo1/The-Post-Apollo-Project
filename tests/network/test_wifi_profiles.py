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
    else: result["802-3-ethernet"]={}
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
if __name__=="__main__": unittest.main()
