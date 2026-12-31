"""Real libnm + private D-Bus inactive profile creation; never system service."""
import base64,json,os,select,subprocess,sys,tempfile
from test_wifi_profiles import p
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
def v(t,x):return GLib.Variant(t,x)
DEV=p.ROOT+"/Devices/9"
KEY=base64.b64encode(bytes(range(1,33))).decode()
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    rows={}
    def props(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",1)
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",int(NM.DeviceType.ETHERNET))
        if name=="Interface":return v("s","eth-fixture")
        if name=="Managed":return v("b",True)
        if name=="ActiveConnection":return v("o","/")
    def call(conn,sender,path,interface,name,args,reply):
        try:
            if name=="ListConnections":out=v("(ao)",(list(rows),))
            elif name=="GetDevices":out=v("(ao)",([DEV],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(rows[path]))
            elif name=="AddConnection2":
                assert args.get_child_value(1).unpack()==33 and args.get_child_value(2).unpack()=={}
                data=p.groups(args.get_child_value(0))
                assert not p.value(data["connection"],"autoconnect")
                assert NM.SimpleConnection.new_from_dbus(p.encode(data)).verify()
                newpath=p.ROOT+"/Settings/"+str(len(rows)+1)
                c=data["connection"];kind=p.value(c,"type")
                # Private daemon checks the actual typed write, not only receipt.
                expected={
                    "infiniband":("infiniband","mtu",2044),
                    "pppoe":("pppoe","username","synthetic@fixture"),
                    "bond":("bond","options",None),
                    "bridge":("bridge","stp",False),
                    "team":("connection","interface-name","team0"),
                    "ip-tunnel":("ip-tunnel","remote","192.0.2.3"),
                    "vlan":("vlan","id",43),
                    "wireguard":("wireguard","private-key",KEY),
                    "gsm":("gsm","apn","fixture.test"),
                    "cdma":("cdma","number","#777"),
                    "macsec":("macsec","parent","eth-fixture")}
                group,key,want=expected[kind]
                if want is not None:assert p.value(data[group],key)==want,(kind,key)
                if kind in {"ip-tunnel","vlan"}:assert p.value(data[kind],"parent")=="eth-fixture"
                if kind=="macsec":
                    if p.value(data["macsec"],"mode",0)==1:
                        assert p.value(data["802-1x"],"identity")=="fixture-user"
                        assert p.value(data["802-1x"],"password")=="fixture-secret"
                    else:assert p.value(data["macsec"],"mka-cak")=="a"*32
                if kind=="pppoe":assert p.value(data["pppoe"],"password")=="fixture-only"
                if kind in {"gsm","cdma"}:assert p.value(data[kind],"password")=="fixture-only"
                # Emulate real GetSettings: secrets intentionally unavailable.
                rows[newpath]=p.groups(NM.SimpleConnection.new_from_dbus(p.encode(data)).to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
                bus.register_object(newpath,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t")),call,props,None)
                out=v("(oa{sv})",(newpath,{}))
            else:raise AssertionError("unsupported or activation action")
            reply.return_value(out)
        except Exception:reply.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic assertion")
    bus.register_object(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao")),call,props,None)
    bus.register_object(p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))+method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}"))),call,props,None)
    bus.register_object(DEV,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Interface","s")+prop("Managed","b")+prop("ActiveConnection","o")),call,props,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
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
            kinds=("infiniband","dsl","bond","bridge","team","ip-tunnel","vlan","macsec","wireguard","mobile","mobile","macsec")
            known={}
            for i,kind in enumerate(kinds):
                prep=cli({"action":"prepare-create","type":kind});assert prep["ok"],prep
                row=prep["template"];assert row["newDraft"] and "id" not in row and not row["autoconnect"]
                previous=known.get(kind,[])
                assert cli({"action":"list","type":kind})["profiles"]==previous
                draft={"name":row["name"],"autoconnect":False,"priority":0}
                bad_draft=None
                if kind in ("bond","bridge","team","ip-tunnel","vlan","wireguard"):
                    draft["link"]={"interfaceName":row["link"]["interfaceName"]}
                if kind=="infiniband":draft["link"]={"mtu":2044}
                if kind=="bridge":draft["link"]["stp"]=False
                if kind=="dsl":
                    bad_draft=dict(draft)
                    draft["dsl"]={"username":"synthetic@fixture","password":"fixture-only"}
                if kind in {"ip-tunnel","vlan","macsec"}:
                    parent=next(x for x in prep["parentChoices"] if x["id"]=="eth-fixture" and x["kind"]=="device")
                    patch={"parent":parent["id"],"parentPath":parent["path"],"parentKind":parent["kind"],"parentVersion":parent["version"]}
                    if kind=="macsec":
                        draft["macsec"]={"interfaceName":row["macsec"]["interfaceName"],**patch}
                        if i==11:draft["enterprise"]={"enabled":True,"method":"pwd","identity":"fixture-user","password":"fixture-secret","macsecUseEap":True,"confirmReplaceSecurity":True}
                        else:draft["macsec"].update({"cak":"a"*32,"ckn":"ab"})
                        bad_draft={**draft,"macsec":{**draft["macsec"],"parentPath":"/wrong"}}
                    else:
                        draft["link"].update(patch)
                        if kind=="ip-tunnel":
                            draft["link"].update({"mode":2,"remote":"192.0.2.3","inputKey":"43"})
                            bad_draft={**draft,"link":{**draft["link"],"remote":"2001:db8::1"}}
                        else:
                            draft["link"]["id"]=43
                            bad_draft={**draft,"link":{**draft["link"],"id":4095}}
                if kind=="wireguard":
                    draft["link"]["privateKey"]=KEY
                    bad_draft={**draft,"link":{**draft["link"],"privateKey":"bad"}}
                if kind=="mobile":
                    draft["mobile"]={"technology":"cdma" if i==10 else "gsm","password":"fixture-only"}
                    if i==10:draft["mobile"]["number"]="#777"
                    else:draft["mobile"].update({"apn":"fixture.test","autoConfig":False,"pin":"1234"})
                    bad_draft={**draft,"mobile":{**draft["mobile"],"technology":"wrong"}}
                req={"action":"create-profile","type":kind,"owner":prep["owner"],"draft":draft}
                if bad_draft is not None:
                    bad=cli({**req,"draft":bad_draft});assert not bad["ok"] and bad["notWritten"],bad
                bad=cli({**req,"owner":":0.0"});assert not bad["ok"] and bad["notWritten"],bad
                bad=cli({**req,"draft":{**draft,"autoconnect":True}});assert not bad["ok"] and bad["notWritten"],bad
                saved=cli(req);assert saved["ok"],(kind,saved)
                actual=saved["profile"];assert actual["type"]==kind and not actual["active"] and not actual["autoconnect"] and actual["version"]=="1"
                assert "fixture-only" not in json.dumps(actual) and KEY not in json.dumps(actual) and "fixture-secret" not in json.dumps(actual)
                cold=cli({"action":"list","type":kind});assert cold["ok"],cold
                assert sorted(cold["profiles"],key=lambda x:x["id"])==sorted(previous+[actual],key=lambda x:x["id"]),cold
                known[kind]=cold["profiles"]
                bad=cli(req);assert not bad["ok"] and bad["notWritten"],bad
                assert cli({"action":"list","type":kind})["profiles"]==known[kind]
            print("NETWORK_CREATE_WIRE_PASS // actual AddConnection2 flags33, cancel/preflight, typed twelve profiles, ten actual types and both mobile/MACsec variants, cold readback, no activation")
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
