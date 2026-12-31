"""Actual Gio D-Bus wire to isolated synthetic NetworkManager service.
This test starts its own session bus, never connects to the host system bus."""
import os
import pathlib
import select
import subprocess
import sys
import time
from test_wifi_profiles import p
from gi.repository import Gio, GLib
from test_wifi_profiles import profile, PATH, UUID

DEVICE="/org/freedesktop/NetworkManager/Devices/7"
ACTIVE="/org/freedesktop/NetworkManager/ActiveConnection/1"
NEW="/org/freedesktop/NetworkManager/Settings/24"

def iface(name,methods="",props=""):
    return GLibNode(f'<node><interface name="{name}">{methods}{props}</interface></node>')

def GLibNode(xml):
    return Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]

def method(name,inputs=(),outputs=()):
    return f'<method name="{name}">'+''.join(f'<arg type="{t}" direction="in"/>' for t in inputs)+''.join(f'<arg type="{t}" direction="out"/>' for t in outputs)+'</method>'

def prop(name,t):return f'<property name="{name}" type="{t}" access="read"/>'

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    # Explicit private address inherited from the harness.
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",GLib.Variant("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",GLib.Variant("(su)",("org.fedoraproject.FirewallD1",0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={"paths":[PATH],"data":{PATH:profile()},"version":{PATH:42},"active":[]}
    def methods(conn,sender,path,interface,name,args,inv):
        try:
            if name=="getZones":out=GLib.Variant("(as)",(["home","work"],))
            elif name=="ListConnections": out=GLib.Variant("(ao)",(state["paths"],))
            elif name=="GetDevices":out=GLib.Variant("(ao)",([DEVICE],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["data"][path]))
            elif name=="Update2":
                mapping=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert flags==65 and opts=={"version-id":state["version"][path]}
                if "psk" in mapping.get("802-11-wireless-security",{}):
                    assert mapping["802-11-wireless-security"].pop("psk").unpack()=="fixture-correct"
                else:
                    assert state["version"][path]==42
                    assert p.value(mapping["connection"],"zone")=="home"
                    assert mapping["connection"]["metered"].get_type_string()=="i" and p.value(mapping["connection"],"metered")==2
                    assert p.value(mapping["connection"],"permissions")==[p.local_permission()]
                    assert p.value(mapping["proxy"],"pac-url")=="https://example.test/proxy.pac"
                    assert p.value(mapping["802-11-wireless"],"mtu")==1450
                    assert p.value(mapping["802-11-wireless-security"],"key-mgmt")=="wpa-psk" and "psk" not in mapping["802-11-wireless-security"]
                state["data"][path]=mapping;state["version"][path]+=1
                out=GLib.Variant("(a{sv})",({},))
            elif name=="DeactivateConnection":
                assert args.unpack()==(ACTIVE,)
                state["active"]=[];out=GLib.Variant("()",())
            elif name=="Delete":
                assert not state["active"]
                state["paths"].remove(path);out=GLib.Variant("()",())
            elif name=="AddAndActivateConnection2":
                settings=p.groups(args.get_child_value(0))
                assert args.get_child_value(1).unpack()==DEVICE and args.get_child_value(2).unpack()=="/"
                assert args.get_child_value(3).unpack()=={"persist":"disk"}
                assert p.value(settings["802-11-wireless-security"],"psk")=="fixture-correct"
                settings["802-11-wireless-security"].pop("psk")
                state["data"][NEW]=settings;state["version"][NEW]=1;state["paths"].append(NEW);state["active"]=[ACTIVE]
                out=GLib.Variant("(ooa{sv})",(NEW,ACTIVE,{}))
            else:raise AssertionError("unexpected method")
            inv.return_value(out)
        except Exception:
            inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","Synthetic wire assertion refused")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return GLib.Variant("t",state["version"][path])
        if name=="ActiveConnections":return GLib.Variant("ao",state["active"])
        if name in {"WirelessEnabled","WirelessHardwareEnabled","Managed"}:return GLib.Variant("b",True)
        if name=="DeviceType" or name=="State":return GLib.Variant("u",2)
        if name=="Interface":return GLib.Variant("s","fixture-wifi")
        if name=="ActiveConnection":return GLib.Variant("o",state["active"][0] if state["active"] else "/")
        if name=="Connection":return GLib.Variant("o",NEW)
        return None
    objects=[
       ("/org/fedoraproject/FirewallD1",iface("org.fedoraproject.FirewallD1.zone",method("getZones",(),("as",)))),
       (p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",))+method("DeactivateConnection",("o",))+method("AddAndActivateConnection2",("a{sa{sv}}","o","o","a{sv}"),("o","o","a{sv}")),prop("ActiveConnections","ao")+prop("WirelessEnabled","b")+prop("WirelessHardwareEnabled","b"))),
       (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
       (DEVICE,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o"))),
       (ACTIVE,iface(p.NM_NAME+".Connection.Active",props=prop("State","u")+prop("Connection","o")))]
    for path in (PATH,NEW):
        objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",))+method("Delete"),prop("VersionId","t"))))
    for path,info in objects:
        bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True)
    GLib.MainLoop().run()

def harness():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        address=daemon.stdout.readline().strip()
        assert address.startswith("unix:")
        os.environ["DBUS_SYSTEM_BUS_ADDRESS"]=address
        service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=os.environ)
        assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
        backend=p.Native()
        inventory=p.execute({"action":"list","type":"wifi"},backend)
        row=inventory["profiles"][0];assert row["id"]==UUID and inventory["devices"][0]["ready"] and inventory["firewallZones"]==["home","work"]
        request={k:row[k] for k in ("id","version","owner","path")}
        saved=p.execute({**request,"action":"edit","draft":{"priority":19,
            "general":{"allUsers":False,"zone":"home","confirmZone":True,"metered":2},
            "link":{"mtu":1450},"proxy":{"method":1,"pacUrl":"https://example.test/proxy.pac"}}},backend)["profile"]
        assert saved["priority"]==19 and saved["version"]=="43" and saved["general"]["zone"]=="home" and not saved["general"]["allUsers"] and saved["general"]["metered"]==2
        try:p.execute({**request,"action":"delete","confirmed":True},backend)
        except p.Refused:pass
        else:raise AssertionError("stale deletion accepted")
        request={k:saved[k] for k in ("id","version","owner","path")}
        password=p.execute({**request,"action":"password","password":"fixture-correct"},backend)
        assert password["profile"]["version"]=="44" and "fixture-correct" not in str(password)
        request={k:password["profile"][k] for k in ("id","version","owner","path")}
        assert p.execute({**request,"action":"delete","confirmed":True},backend)["ok"]
        result=p.execute({"action":"create-hidden","owner":inventory["owner"],"device":DEVICE,"ssid":"Hidden fixture","security":"wpa-psk","password":"fixture-correct","connect":True},backend)
        assert result["profile"]["active"] and result["profile"]["hidden"] and result["notice"].startswith("CONNECTED")
        assert "fixture-correct" not in str(result)
        request={k:result["profile"][k] for k in ("id","version","owner","path")}
        assert not p.execute({**request,"action":"disconnect","confirmed":True},backend)["profile"]["active"]
        print("NETWORK_PROFILE_WIRE_PASS")
    finally:
        if service:service.terminate();service.wait(timeout=3)
        daemon.terminate();daemon.wait(timeout=3)

if __name__=="__main__":
    serve() if "--serve" in sys.argv else harness()
