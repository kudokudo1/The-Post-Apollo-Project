"""Installed libnm and private NetworkManager wire for InfiniBand saved profiles."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, profile
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib, NM

PATH="/org/freedesktop/NetworkManager/Settings/91"
UUID="01000000-0000-4000-8000-000000000091"
DEV="/org/freedesktop/NetworkManager/Devices/9"
OTHER="/org/freedesktop/NetworkManager/Devices/10"
MAC="80:00:00:6D:FE:80:00:00:00:00:00:00:00:02:55:00:70:33:CF:01"
LIVE="81:00:00:5D:FE:80:00:00:00:00:00:00:00:02:55:00:70:33:CF:01"
OTHER_MAC="80:00:00:6D:FE:80:00:00:00:00:00:00:00:02:55:00:70:33:CF:02"
def v(sig,val):return GLib.Variant(sig,val)
def fixture():
    s=profile("802-3-ethernet")
    s["connection"]["uuid"]=v("s",UUID);s["connection"]["type"]=v("s","infiniband");s["connection"]["id"]=v("s","Fixture IB")
    s.pop("802-3-ethernet")
    s["infiniband"]={"mac-address":v("ay",bytes.fromhex(MAC.replace(":",""))),"transport-mode":v("s","datagram"),"mtu":v("u",2044)}
    s["ipv4"]["dns-search"]=v("as",["synthetic.test"])
    assert NM.SimpleConnection.new_from_dbus(p.encode(s)).verify()
    return s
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
                assert p.value(mapping["ipv4"],"dns-search")==["synthetic.test"]
                g=mapping["infiniband"];c=mapping["connection"]
                if state["version"]==91:
                    assert p.value(c,"interface-name")=="fixture-ib" and p.value(g,"mac-address")==list(bytes.fromhex(MAC.replace(":","")))
                    assert p.value(g,"transport-mode")=="connected" and p.value(g,"mtu")==65520
                elif state["version"]==92:
                    assert p.value(c,"interface-name","")=="" and p.value(g,"mac-address",[])==[]
                    assert p.value(g,"transport-mode")=="datagram" and p.value(g,"mtu")==0
                else:raise AssertionError("unexpected write")
                state["version"]+=1;state["data"]=mapping;out=v("(a{sv})",({},))
            else:raise AssertionError("activation or unrelated method refused")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic wire assertion")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state["version"])
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",int(NM.DeviceType.INFINIBAND) if path==DEV else int(NM.DeviceType.ETHERNET))
        if name=="Managed":return v("b",True)
        if name=="Interface":return v("s","fixture-ib" if path==DEV else "fixture-other")
        if name=="ActiveConnection":return v("o","/")
        if name=="HwAddress":return v("s",LIVE if path==DEV else OTHER_MAC)
        if name=="State":return v("u",30)
        return None
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t")))]
    for device in (DEV,OTHER):
        objects.extend([(device,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o")+prop("State","u")+prop("HwAddress","s"))),
            (device,iface(p.NM_NAME+".Device.Infiniband",props=prop("HwAddress","s")))])
    for path,info in objects:bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    # A partition's binding must never be rewritten to a random adapter.
    advanced=fixture();advanced["infiniband"]["p-key"]=v("i",0x8001);advanced["infiniband"]["parent"]=v("s","ib0")
    assert "interfaceName" not in p.ib_link.summary(advanced)["editableFields"]
    try:p.ib_link.edit(advanced,{"interfaceName":""});raise AssertionError("advanced binding accepted")
    except p.ib_link.InfinibandRefused:pass
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as tmp:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=tmp)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(req):
                response=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                return json.loads(response.stdout)
            inv=cli({"action":"list","type":"infiniband"});assert inv["ok"] and len(inv["devices"])==1,inv
            row=inv["profiles"][0];assert row["link"]["macAddress"]==MAC and row["link"]["transportMode"]=="datagram" and row["link"]["mtu"]==2044
            assert inv["devices"][0]["path"]==DEV and inv["devices"][0]["permanentMac"]==LIVE
            request={k:row[k] for k in ("id","version","owner","path")}
            for invalid in ({"interfaceName":"fixture-other","devicePath":OTHER,"deviceMac":OTHER_MAC},
                            {"interfaceName":"fixture-ib","devicePath":DEV,"deviceMac":MAC},{"transportMode":"bogus"},{"mtu":65521}):
                assert not cli({**request,"action":"edit","draft":{"link":invalid}})["ok"]
            assert not cli({**request,"action":"activate","device":DEV})["ok"]
            saved=cli({**request,"action":"edit","draft":{"link":{"interfaceName":"fixture-ib","devicePath":DEV,"deviceMac":LIVE,"transportMode":"connected","mtu":65520}}})
            assert saved["ok"] and saved["profile"]["version"]=="92" and saved["profile"]["link"]["macAddress"]==MAC,saved
            assert not cli({**request,"action":"edit","draft":{"link":{"mtu":1500}}})["ok"]
            request={k:saved["profile"][k] for k in ("id","version","owner","path")}
            saved=cli({**request,"action":"edit","draft":{"link":{"interfaceName":"","devicePath":"","deviceMac":"","transportMode":"datagram","mtu":0}}})
            assert saved["ok"] and saved["profile"]["version"]=="93"
            cold=cli({"action":"list","type":"infiniband"})["profiles"][0]
            assert cold["link"]==saved["profile"]["link"] and cold["link"]["mtu"]==0 and cold["link"]["macAddress"]==""
            print("NETWORK_INFINIBAND_WIRE_PASS // exact IB hardware GUID, typed transport/MTU, no activation, cold readback")
    finally:
        if service:service.terminate();service.wait(timeout=3)
        daemon.terminate();daemon.wait(timeout=3)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()

