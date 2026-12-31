"""Actual libnm and isolated Gio wire for versioned MACsec PSK/EAP replacement."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, v
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib, NM

PATH=p.ROOT+"/Settings/23"
UUID="01000000-0000-4000-8000-000000000023"
DEV=p.ROOT+"/Devices/9"
ALT=p.ROOT+"/Devices/10"
CAK="3a"*16
EAP="fictional-eap-only"
def fixture():
    return {"connection":{"id":v("s","Fixture MACsec"),"uuid":v("s",UUID),"type":v("s","macsec"),"interface-name":v("s","macsec0")},
            "macsec":{"parent":v("s","fixture-eth"),"mode":v("i",0),"mka-ckn":v("s","aabb"),"port":v("i",1),"send-sci":v("b",False)},
            "ipv4":{"method":v("s","auto")},"ipv6":{"method":v("s","auto")}}
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={"doc":fixture(),"version":9}
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="GetDevices":out=v("(ao)",([DEV,ALT],))
            elif name=="ListConnections":out=v("(ao)",([PATH],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["doc"]))
            elif name=="Update2":
                mapping=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert flags==97 and opts=={"version-id":state["version"]} and path==PATH
                assert NM.SimpleConnection.new_from_dbus(p.encode(mapping)).verify()
                g=mapping["macsec"];assert p.value(g,"send-sci") is False
                n=state["version"]
                if n==9:
                    assert p.value(g,"parent")=="fixture-alt"
                    assert p.value(g,"mode")==0 and p.value(g,"port")==9 and p.value(g,"validation")==1 and p.value(g,"encrypt") is False
                    assert p.value(g,"mka-ckn")=="aabb" and "mka-cak" not in g
                elif n==10:
                    assert p.value(g,"mode")==1 and "mka-cak" not in g and "mka-ckn" not in g
                    assert p.value(mapping["802-1x"],"eap")==["pwd"] and mapping["802-1x"].pop("password").unpack()==EAP
                elif n==11:
                    assert p.value(g,"mode")==0 and p.value(g,"mka-ckn")=="1234" and "802-1x" not in mapping
                    assert g.pop("mka-cak").unpack()==CAK
                else:raise AssertionError("unexpected update")
                state["doc"]=mapping;state["version"]+=1;out=v("(a{sv})",({},))
            else:raise AssertionError("unexpected action")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Refused","synthetic assertion")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state["version"])
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",1)
        if name=="Managed":return v("b",True)
        if name=="Interface":return v("s","fixture-eth" if path==DEV else "fixture-alt")
        if name=="ActiveConnection":return v("o","/")
        if name=="State":return v("u",30)
        if name=="PermHwAddress":return v("s","02:01:02:03:04:05")
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t"))),
        (DEV,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o")+prop("State","u"))),
        (DEV,iface(p.NM_NAME+".Device.Wired",props=prop("PermHwAddress","s")))]
    objects.extend([(ALT,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o")+prop("State","u"))),(ALT,iface(p.NM_NAME+".Device.Wired",props=prop("PermHwAddress","s")))])
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0];address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as directory:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=directory)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(req):
                out=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,check=True,timeout=15,env=env)
                assert CAK not in out.stdout+out.stderr and EAP not in out.stdout+out.stderr
                return json.loads(out.stdout)
            def receipt(row):return {k:row[k] for k in ("owner","path","id","version")}
            inv=cli({"action":"list","type":"macsec"});assert inv["ok"],inv
            row=inv["profiles"][0];assert row["macsec"]["mode"]==0 and row["macsec"]["ckn"]=="aabb" and "cak" not in row["macsec"]
            req=receipt(row)
            for bad in ({"port":0},{"validation":7},{"encrypt":"true"},{"ckn":"abc"},{"cak":"0"*64},{"mode":1}):
                assert not cli({**req,"action":"edit","draft":{"macsec":bad}})["ok"],bad
            parent=next(r for r in inv["parentChoices"] if r["id"]=="fixture-alt")
            patch={"parent":parent["id"],"parentPath":parent["path"],"parentKind":parent["kind"],"parentVersion":parent["version"]}
            assert not cli({**req,"action":"edit","draft":{"macsec":dict(patch,parentPath=DEV)}})["ok"]
            saved=cli({**req,"action":"edit","draft":{"macsec":{"port":9,"validation":1,"encrypt":False,**patch}}});assert saved["ok"],saved
            row=saved["profile"];assert row["version"]=="10" and row["macsec"]["port"]==9
            d={"enabled":True,"macsecUseEap":True,"method":"pwd","identity":"fixture","password":EAP}
            assert not cli({**receipt(row),"action":"enterprise","draft":d})["ok"]
            d["confirmReplaceSecurity"]=True
            saved=cli({**receipt(row),"action":"enterprise","draft":d});assert saved["ok"],saved
            row=saved["profile"];assert row["version"]=="11" and row["macsec"]["mode"]==1 and row["securityDetails"]["enterprise"]["method"]=="pwd"
            assert not cli({**receipt(row),"action":"enterprise","draft":{"enabled":False,"confirmDisable":True}})["ok"]
            d={"mode":0,"cak":CAK,"ckn":"1234"}
            assert not cli({**receipt(row),"action":"edit","draft":{"macsec":d}})["ok"]
            d["confirmReplaceSecurity"]=True
            saved=cli({**receipt(row),"action":"edit","draft":{"macsec":d}});assert saved["ok"],saved
            row=saved["profile"];assert row["version"]=="12" and row["macsec"]["mode"]==0 and row["macsec"]["ckn"]=="1234" and not row["securityDetails"]["enterprise"]["enabled"]
            assert not cli({**receipt(row),"version":"11","action":"edit","draft":{"macsec":{"port":10}}})["ok"]
            assert cli({"action":"list","type":"macsec"})["profiles"][0]["version"]=="12"
        print("NETWORK_MACSEC_PROFILE_WIRE_PASS")
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
