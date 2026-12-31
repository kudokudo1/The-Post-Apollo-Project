"""Actual libnm/isolated D-Bus proof of saved Bond controller settings."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, profile
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib, NM
PATH="/org/freedesktop/NetworkManager/Settings/91"
UUID="01000000-0000-4000-8000-000000000091"
def v(sig,val):return GLib.Variant(sig,val)
def fixture():
    s=profile("802-3-ethernet")
    s["connection"]["uuid"]=v("s",UUID);s["connection"]["type"]=v("s","bond");s["connection"]["id"]=v("s","Fixture Bond")
    s["connection"]["interface-name"]=v("s","bond0")
    s["bond"]={"options":v("a{ss}",{"mode":"active-backup","miimon":"100","updelay":"200","downdelay":"300","use_carrier":"1"})}
    s["802-3-ethernet"]["mtu"]=v("u",1500)
    s["ipv4"]["dns-search"]=v("as",["synthetic.test"])
    assert NM.SimpleConnection.new_from_dbus(p.encode(s)).verify()
    return s
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={"data":fixture(),"version":91}
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="ListConnections":out=v("(ao)",([PATH],))
            elif name=="GetDevices":out=v("(ao)",([],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["data"]))
            elif name=="Update2":
                current=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert path==PATH and opts=={"version-id":state["version"]} and flags==65
                assert NM.SimpleConnection.new_from_dbus(p.encode(current)).verify()
                assert p.value(current["ipv4"],"dns-search")==["synthetic.test"]
                options=p.value(current["bond"],"options")
                assert options["use_carrier"]=="1"
                if state["version"]==91:
                    assert p.value(current["connection"],"interface-name")=="bond9"
                    assert p.value(current["802-3-ethernet"],"mtu")==9000
                    assert options["mode"]=="balance-xor" and options["arp_interval"]=="1000" and options["arp_ip_target"]=="192.0.2.1,192.0.2.2" and options["miimon"]=="0"
                    assert "updelay" not in options and "downdelay" not in options
                elif state["version"]==92:
                    assert options["mode"]=="802.3ad" and options["miimon"]=="200" and options["updelay"]=="400" and options["downdelay"]=="600"
                    assert options["arp_interval"]=="0" and "arp_ip_target" not in options
                    assert p.value(current["802-3-ethernet"],"mtu")==0
                else:raise AssertionError("unexpected write")
                state["data"]=current;state["version"]+=1;out=v("(a{sv})",({},))
            else:raise AssertionError("activation or unrelated operation")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic assertion")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state["version"])
        if name=="ActiveConnections":return v("ao",[])
        return None
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t")))]
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    for mode in p.bond_link.MODES:
        s=fixture()
        p.compile_edit(s,{"link":{"mode":mode}})
        assert p.bond_link.summary(s)["mode"]==mode
    s=fixture();p.compile_edit(s,{"link":{"primary":"eth9"}});assert p.bond_link.summary(s)["primary"]=="eth9"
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
                result=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                return json.loads(result.stdout)
            inv=cli({"action":"list","type":"bond"});assert inv["ok"],inv
            row=inv["profiles"][0];assert row["link"]["mode"]=="active-backup" and row["link"]["frequency"]==100 and row["link"]["mtu"]==1500
            request={k:row[k] for k in ("id","version","owner","path")}
            for draft in ({"frequency":100,"upDelay":99},{"mode":"balance-alb","monitoring":"arp","frequency":1000,"arpTargets":["192.0.2.1"]},{"monitoring":"arp","frequency":1000,"arpTargets":[]},{"mtu":65536},{"interfaceName":"../bad"}):
                assert not cli({**request,"action":"edit","draft":{"link":draft}})["ok"]
            assert not cli({**request,"action":"activate","device":"/org/freedesktop/NetworkManager/Devices/9"})["ok"]
            saved=cli({**request,"action":"edit","draft":{"link":{"interfaceName":"bond9","mtu":9000,"mode":"balance-xor","monitoring":"arp","frequency":1000,"upDelay":0,"downDelay":0,"arpTargets":["192.0.2.1","192.0.2.2"]}}})
            assert saved["ok"] and saved["profile"]["version"]=="92",saved
            assert saved["profile"]["link"]["monitoring"]=="arp" and saved["profile"]["link"]["arpTargets"]==["192.0.2.1","192.0.2.2"]
            assert not cli({**request,"action":"edit","draft":{"link":{"mtu":1500}}})["ok"]
            request={k:saved["profile"][k] for k in ("id","version","owner","path")}
            saved=cli({**request,"action":"edit","draft":{"link":{"mode":"802.3ad","monitoring":"mii","frequency":200,"upDelay":400,"downDelay":600,"arpTargets":[],"mtu":0}}})
            assert saved["ok"] and saved["profile"]["version"]=="93",saved
            cold=cli({"action":"list","type":"bond"})["profiles"][0]
            assert cold["link"]==saved["profile"]["link"] and cold["link"]["mtu"]==0 and cold["link"]["advancedOptions"]==["use_carrier"]
            print("NETWORK_BOND_WIRE_PASS // seven modes, real MII/ARP, exact MTU, preserved advanced options, no activation, cold readback")
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()

