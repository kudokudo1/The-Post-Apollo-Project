"""Native libnm and private Gio D-Bus wire for exact saved Ethernet edits."""
import json, os, pathlib, select, subprocess, sys
from test_wifi_profiles import p, profile
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib, NM

PATH="/org/freedesktop/NetworkManager/Settings/91"
UUID="01000000-0000-4000-8000-000000000091"
DEV="/org/freedesktop/NetworkManager/Devices/9"
OTHER="/org/freedesktop/NetworkManager/Devices/10"
PASSWORD="11:22:33:44:55:66"
MAC="02:AA:BB:CC:DD:91"
def v(sig,val):return GLib.Variant(sig,val)
def fixture():
    s=profile("802-3-ethernet")
    s["connection"]["uuid"]=v("s",UUID)
    s["802-3-ethernet"]["mac-address"]=v("ay",bytes.fromhex("02AABBCCDD91"))
    s["ipv4"]["dns-search"]=v("as",["synthetic.test"])
    return s
def draft():
    return {"interfaceName":"fixture-eth","devicePath":DEV,"deviceMac":MAC,"clonedMac":"stable","mtu":9000,
        "wakeOnLan":2|4|8|16|32|64,"wakePassword":PASSWORD,"autoNegotiate":True,"speed":1000,"duplex":"full"}
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={"data":fixture(),"version":91}
    def methods(conn,sender,path,interface,name,args,inv):
        try:
            if name=="ListConnections":out=v("(ao)",([PATH],))
            elif name=="GetDevices":out=v("(ao)",([DEV,OTHER],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["data"]))
            elif name=="Update2":
                mapping=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert path==PATH and opts=={"version-id":state["version"]} and flags==65
                assert NM.SimpleConnection.new_from_dbus(p.encode(mapping)).verify()
                g=mapping["802-3-ethernet"]
                assert p.value(mapping["ipv4"],"dns-search")==["synthetic.test"] and p.value(g,"mac-address")==list(bytes.fromhex("02AABBCCDD91"))
                if state["version"]==91:
                    assert p.value(mapping["connection"],"interface-name")=="fixture-eth"
                    assert g["assigned-mac-address"].get_type_string()=="s" and p.value(g,"assigned-mac-address")=="stable"
                    assert g["mtu"].get_type_string()=="u" and p.value(g,"mtu")==9000
                    assert g["wake-on-lan"].get_type_string()=="u" and p.value(g,"wake-on-lan")==126
                    assert g["wake-on-lan-password"].get_type_string()=="s" and p.value(g,"wake-on-lan-password")==PASSWORD
                    assert p.value(g,"auto-negotiate") is True and p.value(g,"speed")==1000 and p.value(g,"duplex")=="full"
                elif state["version"]==92:
                    assert p.value(g,"wake-on-lan")==32768 and not p.value(g,"wake-on-lan-password","")
                    assert p.value(g,"assigned-mac-address")=="02:12:34:56:78:90" and p.value(g,"mtu")==0 and not p.value(mapping["connection"],"interface-name","")
                    assert p.value(g,"auto-negotiate") is False and p.value(g,"speed")==100 and p.value(g,"duplex")=="half"
                else:raise AssertionError("unexpected update")
                state["version"]+=1;state["data"]=mapping;out=v("(a{sv})",({},))
            else:raise AssertionError("unexpected method")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic wire assertion")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state["version"])
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",1)
        if name=="Managed":return v("b",True)
        if name=="Interface":return v("s","fixture-eth" if path==DEV else "fixture-other")
        if name=="ActiveConnection":return v("o","/")
        if name=="PermHwAddress":return v("s",MAC if path==DEV else "02:BB:BB:CC:DD:92")
        return None
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t")))]
    for device in (DEV,OTHER):
        objects.extend([(device,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o"))),
            (device,iface(p.NM_NAME+".Device.Wired",props=prop("PermHwAddress","s")))])
    for path,info in objects:bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        os.environ["DBUS_SYSTEM_BUS_ADDRESS"]=address
        service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=os.environ)
        assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
        def cli(req):
            proc=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=os.environ,check=True,timeout=15)
            assert PASSWORD not in proc.stdout and PASSWORD not in proc.stderr
            return json.loads(proc.stdout)
        inv=cli({"action":"list","type":"ethernet"});assert inv["ok"] and len(inv["devices"])==2
        row=inv["profiles"][0];assert row["link"]["macAddress"]==MAC and row["link"]["wakeOnLan"]==1
        request={k:row[k] for k in ("id","version","owner","path")}
        for invalid in ({"interfaceName":"fixture-other","devicePath":OTHER,"deviceMac":"02:BB:BB:CC:DD:92"},
                        {"interfaceName":"fixture-eth","devicePath":OTHER,"deviceMac":MAC},{"clonedMac":"FF:FF:FF:FF:FF:FF"},
                        {"wakeOnLan":1|64},{"wakeOnLan":32768|64},{"wakeOnLan":2,"wakePassword":PASSWORD},{"speed":100}):
            assert not cli({**request,"action":"edit","draft":{"link":invalid}})["ok"]
        saved=cli({**request,"action":"edit","draft":{"link":draft()}})
        assert saved["ok"] and saved["profile"]["version"]=="92" and saved["profile"]["link"]["wakePasswordConfigured"] is True
        assert saved["profile"]["link"]["wakeOnLan"]==126 and saved["profile"]["link"]["clonedMac"]=="stable"
        assert not cli({**request,"action":"edit","draft":{"link":{"mtu":1500}}})["ok"]
        request={k:saved["profile"][k] for k in ("id","version","owner","path")}
        assert not cli({**request,"action":"edit","draft":{"link":{"wakeOnLan":32768}}})["ok"]
        saved=cli({**request,"action":"edit","draft":{"link":{"interfaceName":"","devicePath":"","deviceMac":"","clonedMac":"02:12:34:56:78:90","mtu":0,"wakeOnLan":32768,"wakePassword":"","autoNegotiate":False,"speed":100,"duplex":"half"}}})
        assert saved["ok"] and saved["profile"]["version"]=="93" and not saved["profile"]["link"]["wakePasswordConfigured"]
        cold=cli({"action":"list","type":"ethernet"})["profiles"][0]
        assert cold["link"]==saved["profile"]["link"]
        print("NETWORK_ETHERNET_WIRE_PASS // native libnm, exact version, device compatibility, masked password, cold readback")
    finally:
        if service:service.terminate();service.wait(timeout=3)
        daemon.terminate();daemon.wait(timeout=3)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
