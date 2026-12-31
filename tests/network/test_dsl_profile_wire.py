"""Actual libnm and private Gio wire for PPPoE profile drafts; no host network."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, profile, v, PATH, UUID
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
DEVICE=p.ROOT+"/Devices/9"
ADSL=p.ROOT+"/Settings/29"
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    doc=profile("802-3-ethernet");doc["connection"]["type"]=v("s","pppoe");doc["connection"]["interface-name"]=v("s","ppp0")
    doc["pppoe"]={"username":v("s","old-user"),"password-flags":v("u",0)}
    doc["ppp"]={"mtu":v("u",1492)}
    doc["ipv6"]["dns-search"]=v("as",["preserve.example"])
    adsl=profile("802-3-ethernet");adsl["connection"]["type"]=v("s","adsl");adsl["connection"]["uuid"]=v("s","01000000-0000-4000-8000-000000000029")
    state={"data":{PATH:doc,ADSL:adsl},"version":9}
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="GetDevices":out=v("(ao)",([DEVICE],))
            elif name=="ListConnections":out=v("(ao)",([PATH,ADSL],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["data"][path]))
            elif name=="Update2":
                assert path==PATH
                updated=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert opts=={"version-id":state["version"]}
                assert NM.SimpleConnection.new_from_dbus(p.encode(updated)).verify()
                assert p.value(updated["ipv6"],"dns-search")==["preserve.example"]
                assert p.value(updated["ppp"],"mtu")==1492
                if state["version"]==9:
                    assert flags==65 and "password" not in updated["pppoe"]
                    assert p.value(updated["pppoe"],"parent")=="fixture-eth" and p.value(updated["connection"],"interface-name")=="ppp7"
                    assert p.value(updated["pppoe"],"username")=="fixture-user" and p.value(updated["pppoe"],"service")=="fixture-service"
                    for k in ("refuse-pap","require-mppe","require-mppe-128","mppe-stateful","nobsdcomp","nodeflate","no-vj-comp"):
                        assert updated["ppp"][k].get_type_string()=="b" and p.value(updated["ppp"],k) is True
                    assert p.value(updated["ppp"],"lcp-echo-interval")==30 and p.value(updated["ppp"],"lcp-echo-failure")==3
                elif state["version"]==10:
                    assert flags==97 and updated["pppoe"].pop("password").unpack()=="fictional-secret-123"
                else:raise AssertionError("unexpected write")
                state["data"][path]=updated;state["version"]+=1;out=v("(a{sv})",({},))
            else:raise AssertionError("no activation admitted")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","private DSL witness rejected")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state["version"] if path==PATH else 1)
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",int(NM.DeviceType.ETHERNET))
        if name=="Interface":return v("s","fixture-eth")
        if name=="Managed":return v("b",True)
        if name=="ActiveConnection":return v("o","/")
        if name=="PermHwAddress":return v("s","02:01:02:03:04:05")
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),(p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))))]
    for path in (PATH,ADSL):objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t"))))
    objects.extend([(DEVICE,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Interface","s")+prop("Managed","b")+prop("ActiveConnection","o"))),(DEVICE,iface(p.NM_NAME+".Device.Wired",props=prop("PermHwAddress","s")))])
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        with tempfile.TemporaryDirectory() as root:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=daemon.stdout.readline().strip(),XDG_DATA_HOME=root)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(request):
                proc=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(request)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                assert "fictional-secret-123" not in proc.stdout+proc.stderr
                return json.loads(proc.stdout)
            result=cli({"action":"list","type":"dsl"});assert result["ok"] and len(result["profiles"])==1 and result["devices"][0]["name"]=="fixture-eth",result
            row=result["profiles"][0];assert row["dsl"]["username"]=="old-user" and row["dsl"]["passwordEditable"] and "password" not in row["dsl"]
            req={k:row[k] for k in ("owner","id","path","version")}
            assert not cli({**req,"action":"edit","draft":{"dsl":{"parent":"wrong","parentPath":DEVICE}}})["ok"]
            draft={"dsl":{"parent":"fixture-eth","parentPath":DEVICE,"interfaceName":"ppp7","username":"fixture-user","service":"fixture-service"},"ppp":{"refuse-pap":True,"require-mppe":True,"require-mppe-128":True,"mppe-stateful":True,"nobsdcomp":True,"nodeflate":True,"no-vj-comp":True,"lcp-echo-interval":30,"lcp-echo-failure":3}}
            saved=cli({**req,"action":"edit","draft":draft});assert saved["ok"] and saved["profile"]["version"]=="10",saved
            assert saved["profile"]["dsl"]["parent"]=="fixture-eth" and saved["profile"]["ppp"]["fields"]["require-mppe-128"]
            assert not cli({**req,"action":"edit","draft":draft})["ok"]
            req={k:saved["profile"][k] for k in ("owner","id","path","version")}
            saved=cli({**req,"action":"edit","draft":{"dsl":{"password":"fictional-secret-123"}}});assert saved["ok"] and saved["profile"]["version"]=="11",saved
            assert "password" not in saved["profile"]["dsl"]
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
    print("NETWORK_DSL_WIRE_PASS")
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
