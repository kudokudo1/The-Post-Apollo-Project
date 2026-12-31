"""Actual private libnm/Gio GSM/CDMA profile read/write and modem receipt."""
import json,os,select,subprocess,sys,tempfile
from test_wifi_profiles import p,profile,v
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
GSM=p.ROOT+"/Settings/41";CDMA=p.ROOT+"/Settings/42";DEV=p.ROOT+"/Devices/9"
GSM_ID="01000000-0000-4000-8000-000000000041";CDMA_ID="01000000-0000-4000-8000-000000000042"
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    data={}
    for path,uid,kind in ((GSM,GSM_ID,"gsm"),(CDMA,CDMA_ID,"cdma")):
        d=profile(kind);d["connection"].update(uuid=v("s",uid),id=v("s","Fixture "+kind))
        d[kind]=p.mobile_link.initial_group(kind);d["ipv6"]["dns-search"]=v("as",["preserve.example"]);data[path]=d
    data[GSM]["gsm"].update(**{"number":v("s","*99#"),"sim-operator-id":v("s","310260"),"initial-eps-bearer-apn":v("s","keep-eps"),"password-flags":v("u",0),"pin-flags":v("u",0)})
    data[CDMA]["cdma"]["password-flags"]=v("u",1)
    versions={GSM:9,CDMA:10}
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="GetDevices":out=v("(ao)",([DEV],))
            elif name=="ListConnections":out=v("(ao)",([GSM,CDMA],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(data[path]))
            elif name=="Update2":
                doc=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();assert args.get_child_value(2).unpack()=={"version-id":versions[path]}
                assert NM.SimpleConnection.new_from_dbus(p.encode(doc)).verify()
                assert p.value(doc["ipv6"],"dns-search")==["preserve.example"]
                if path==GSM:
                    g=doc["gsm"];assert p.value(g,"number")=="*99#" and p.value(g,"sim-operator-id")=="310260" and p.value(g,"initial-eps-bearer-apn")=="keep-eps"
                    assert p.value(g,"password-flags")==0 and p.value(g,"pin-flags")==0
                    if versions[path]==9:
                        assert flags==65 and p.value(g,"apn")=="fixture.data" and p.value(g,"network-id")=="310260" and p.value(g,"home-only") is True and p.value(g,"device-id")=="fixture-modem-id"
                        assert g["home-only"].get_type_string()=="b" and "password" not in g and "pin" not in g
                    else:
                        assert flags==97 and g.pop("password").unpack()=="fictional-secret-123" and g.pop("pin").unpack()=="1234"
                else:
                    assert flags==65 and p.value(doc["cdma"],"number")=="#777" and p.value(doc["cdma"],"username")=="fixture-cdma" and p.value(doc["cdma"],"password-flags")==1
                data[path]=doc;versions[path]+=1;out=v("(a{sv})",({},))
            else:raise AssertionError("no activation admitted")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","private mobile witness rejected")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",versions[path])
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",int(NM.DeviceType.MODEM))
        if name=="Interface":return v("s","fixture-wwan")
        if name=="Managed":return v("b",True)
        if name=="DeviceId":return v("s","fixture-modem-id")
        if name in {"CurrentCapabilities","ModemCapabilities"}:return v("u",4|8|64)
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),(p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))))]
    for path in data:objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t"))))
    objects.extend([(DEV,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Interface","s")+prop("Managed","b"))),(DEV,iface(p.NM_NAME+".Device.Modem",props=prop("DeviceId","s")+prop("CurrentCapabilities","u")+prop("ModemCapabilities","u")))])
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
    # New profile skeletons must verify before the common creator can persist.
    for kind in ("gsm","cdma"):
        d=profile(kind);d[kind]=p.mobile_link.initial_group(kind);assert NM.SimpleConnection.new_from_dbus(p.encode(d)).verify()
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        with tempfile.TemporaryDirectory() as root:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=daemon.stdout.readline().strip(),XDG_DATA_HOME=root)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(r):
                proc=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(r)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                assert "fictional-secret-123" not in proc.stdout+proc.stderr
                return json.loads(proc.stdout)
            result=cli({"action":"list","type":"mobile"});assert result["ok"] and len(result["profiles"])==2,result
            assert result["devices"][0]["gsm"] and result["devices"][0]["deviceId"]=="fixture-modem-id"
            assert all(set(plan)=={"label","apn"} for c in result["mobileProviders"] for plan in c["plans"])
            gsm=next(r for r in result["profiles"] if r["id"]==GSM_ID);cdma=next(r for r in result["profiles"] if r["id"]==CDMA_ID)
            req={k:gsm[k] for k in ("owner","id","path","version")}
            assert gsm["mobile"]["number"]=="*99#" and gsm["mobile"]["simConstrained"] and "pin" not in gsm["mobile"]
            for bad in ({"deviceId":"wrong","devicePath":DEV},{"networkId":"123"},{"number":"*1#"},{"apn":"bad space"},{"pin":"123"}):
                assert not cli({**req,"action":"edit","draft":{"mobile":bad}})["ok"]
            d={"apn":"fixture.data","autoConfig":False,"networkId":"310260","allowRoaming":False,"deviceId":"fixture-modem-id","devicePath":DEV}
            res=cli({**req,"action":"edit","draft":{"mobile":d}});assert res["ok"] and res["profile"]["version"]=="10",res
            assert res["profile"]["mobile"]["allowRoaming"] is False and res["profile"]["mobile"]["deviceId"]==d["deviceId"]
            req={k:res["profile"][k] for k in ("owner","id","path","version")}
            res=cli({**req,"action":"edit","draft":{"mobile":{"password":"fictional-secret-123","pin":"1234"}}});assert res["ok"] and res["profile"]["version"]=="11",res
            assert "password" not in res["profile"]["mobile"] and "pin" not in res["profile"]["mobile"]
            req={k:cdma[k] for k in ("owner","id","path","version")}
            assert not cli({**req,"action":"edit","draft":{"mobile":{"apn":"not-applicable"}}})["ok"]
            assert not cli({**req,"action":"edit","draft":{"mobile":{"password":"fictional-secret-123"}}})["ok"]
            res=cli({**req,"action":"edit","draft":{"mobile":{"number":"#777","username":"fixture-cdma"}}});assert res["ok"] and res["profile"]["version"]=="11",res
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
    print("NETWORK_MOBILE_WIRE_PASS")
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
