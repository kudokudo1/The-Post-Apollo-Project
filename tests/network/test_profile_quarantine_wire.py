"""Actual isolated GIO D-Bus and installed libnm, cold helper every request.
The private fake NM server keeps a credential separately; GetSecrets is not
even exposed. Update2 must never transmit it or overwrite unrelated settings.
"""
import json
import os
import pathlib
import select
import subprocess
import sys
import tempfile
from test_wifi_profile_wire import iface, method, prop, DEVICE
from test_wifi_profiles import p, profile, PATH, UUID
from gi.repository import Gio, GLib

SECRET="fixture-never-read-secret"
ACTIVE="/org/freedesktop/NetworkManager/ActiveConnection/1"
INCUMBENT="/org/freedesktop/NetworkManager/ActiveConnection/2"
INCUMBENT_PROFILE="/org/freedesktop/NetworkManager/Settings/24"
AP="/org/freedesktop/NetworkManager/AccessPoint/1"

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",GLib.Variant("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={"settings":profile(),"version":42,"exists":True,"secret":SECRET,"active":False,"incumbent":True}
    original=p.digest(state["settings"])
    def methods(conn,sender,path,interface,name,args,inv):
        try:
            if name=="ListConnections":out=GLib.Variant("(ao)",([PATH] if state["exists"] else [],))
            elif name=="GetDevices":out=GLib.Variant("(ao)",([DEVICE],))
            elif name=="GetAllAccessPoints":out=GLib.Variant("(ao)",([AP],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["settings"]))
            elif name=="Update2":
                data=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert opts=={"version-id":state["version"]}
                if "psk" in data["802-11-wireless-security"]:
                    assert state["version"]==46 and state["incumbent"] and not state["active"] and flags==97
                    assert data["802-11-wireless-security"].pop("psk").unpack()=="fixture-correct"
                else:assert state["secret"]==SECRET
                assert p.value(data["connection"],"uuid")==UUID
                assert p.value(data["802-11-wireless-security"],"key-mgmt")=="wpa-psk"
                if p.marker(data):
                    assert p.value(data["connection"],"interface-name").startswith("pa-trash-") and flags==97 and p.marker(data)["autoconnect"] is True and p.value(data["connection"],"autoconnect")==False
                else:
                    assert not p.value(data["connection"],"interface-name") and flags==(97 if state["version"] in {45,46} else 65) and p.digest(data)==original and p.value(data["connection"],"autoconnect",True)
                state["settings"]=data;state["version"]+=1;out=GLib.Variant("(a{sv})",({},))
            elif name=="ActivateConnection":
                assert args.unpack()==(PATH,DEVICE,"/") and state["version"]==47 and state["incumbent"] and not state["active"] and not p.marker(state["settings"])
                state["active"]=True;state["incumbent"]=False;out=GLib.Variant("(o)",(ACTIVE,))
            elif name=="DeactivateConnection":
                assert args.unpack()==(ACTIVE,) and state["active"];state["active"]=False;out=GLib.Variant("()",())
            elif name=="Delete":
                assert state["exists"] and p.marker(state["settings"]) and state["secret"]==SECRET
                state["exists"]=False;out=GLib.Variant("()",())
            else:raise AssertionError("unexpected method")
            inv.return_value(out)
        except Exception:
            inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","Synthetic wire assertion refused")
    def properties(conn,sender,path,interface,name):
        if name=="Ssid":return GLib.Variant("ay",b"Synthetic lab")
        if name=="HwAddress":return GLib.Variant("s","02:01:02:03:04:05")
        if name=="Mode":return GLib.Variant("u",2)
        if name=="RsnFlags":return GLib.Variant("u",1416)
        if name=="Frequency":return GLib.Variant("u",2412)
        if name=="VersionId":return GLib.Variant("t",state["version"])
        if name=="ActiveConnections":return GLib.Variant("ao",[ACTIVE] if state["active"] else [INCUMBENT] if state["incumbent"] else [])
        if name in {"WirelessEnabled","WirelessHardwareEnabled","Managed"}:return GLib.Variant("b",True)
        if name=="DeviceType":return GLib.Variant("u",2)
        if name=="Interface":return GLib.Variant("s","fixture")
        if name=="ActiveConnection":return GLib.Variant("o",ACTIVE if state["active"] else INCUMBENT if state["incumbent"] else "/")
        if name=="Connection":return GLib.Variant("o",INCUMBENT_PROFILE if path==INCUMBENT else PATH)
        if name=="State":return GLib.Variant("u",2 if state["active"] else 4)
    objects=[
      (p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",))+method("ActivateConnection",("o","o","o"),("o",))+method("DeactivateConnection",("o",)),prop("ActiveConnections","ao")+prop("WirelessEnabled","b")+prop("WirelessHardwareEnabled","b"))),
      (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
      (DEVICE,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o"))),
      (DEVICE,iface(p.NM_NAME+".Device.Wireless",method("GetAllAccessPoints",(),("ao",)))),
      (AP,iface(p.NM_NAME+".AccessPoint",props=prop("Ssid","ay")+prop("HwAddress","s")+prop("Mode","u")+prop("RsnFlags","u")+prop("Frequency","u"))),
      (INCUMBENT,iface(p.NM_NAME+".Connection.Active",props=prop("Connection","o")+prop("State","u"))),
      (ACTIVE,iface(p.NM_NAME+".Connection.Active",props=prop("Connection","o")+prop("State","u"))),
      (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",))+method("Delete"),prop("VersionId","t")))]
    for path,info in objects:bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def harness():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    service=None
    with tempfile.TemporaryDirectory() as data:
        try:
            assert select.select([daemon.stdout],[],[],5)[0]
            address=daemon.stdout.readline().strip();assert address.startswith("unix:")
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=data)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(req):
                result=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                assert SECRET not in result.stdout+result.stderr and "fixture-correct" not in result.stdout+result.stderr
                return json.loads(result.stdout)
            def inventory():return cli({"action":"list","type":"wifi"})
            def action(kind,row):return cli({"action":kind,"confirmed":True,**{k:row[k] for k in ("id","version","owner","path")}})
            r=inventory()["profiles"][0];assert r["autoconnect"] and r["version"]=="42"
            trashed=action("trash",r);assert trashed["ok"] and trashed["profile"]["version"]=="43"
            assert not action("trash",r)["ok"]
            cold=inventory();assert not cold["profiles"] and cold["trashedProfiles"][0]["trashState"]=="TRASHED"
            assert not cli({"action":"check-wifi","ssid":"Synthetic lab"})["ok"]
            assert cli({"action":"check-wifi","ssid":"unrelated"})["ok"]
            assert not cli({"action":"activate","device":DEVICE,**{k:trashed["profile"][k] for k in ("id","version","owner","path")}})["ok"]
            restore=action("restore",cold["trashedProfiles"][0]);assert restore["ok"] and restore["profile"]["version"]=="44" and restore["profile"]["autoconnect"]
            second=action("trash",inventory()["profiles"][0]);assert second["ok"]
            plan=cli({"action":"plan-wifi-connect","ssid":"Synthetic lab","deviceName":"fixture","security":"sae","profileIds":[]})
            assert plan["ok"] and plan["route"]=="restore" and plan["profile"]["id"]==UUID and plan["device"]==DEVICE
            exact=action("restore-for-connect",plan["profile"])
            assert exact["ok"] and exact["profile"]["version"]=="46" and not exact["profile"]["active"] and exact["profile"]["autoconnect"]
            assert not inventory()["trashedProfiles"]
            preflight=cli({"action":"plan-wifi-connect","ssid":"Synthetic lab","deviceName":"fixture","security":"sae","profileIds":[]})
            assert preflight["route"]=="activate" and preflight["deviceActive"] and preflight["profile"]["passwordEditable"]
            saved=cli({"action":"password-for-connect","password":"fixture-correct",**{k:exact["profile"][k] for k in ("id","version","owner","path")}})
            assert saved["ok"] and not saved["profile"]["active"] and saved["profile"]["version"]=="47"
            connected=cli({"action":"activate","device":plan["device"],**{k:saved["profile"][k] for k in ("id","version","owner","path")}})
            assert connected["ok"] and connected["profile"]["active"] and connected["profile"]["id"]==UUID
            disconnected=action("disconnect",connected["profile"]);assert disconnected["ok"] and not disconnected["profile"]["active"]
            assert action("trash",disconnected["profile"])["ok"]
            assert action("burn-trashed",inventory()["trashedProfiles"][0])["ok"]
            assert not inventory()["profiles"] and not inventory()["trashedProfiles"]
            assert SECRET not in pathlib.Path(data,"post-apollo-network-trash","receipts-v1.json").read_text()
            print("NETWORK_PROFILE_QUARANTINE_WIRE_PASS actual CAS, atomic marker, cold restore, exact burn and denied generic activation; no GetSecrets")
        finally:
            if service:service.terminate();service.wait(timeout=3)
            daemon.terminate();daemon.wait(timeout=3)

if __name__=="__main__":serve() if "--serve" in sys.argv else harness()
