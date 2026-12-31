"""Real libnm syntax and private NetworkManager D-Bus mock, no real tunnels."""
import base64,json,os,select,subprocess,sys,tempfile
from test_wifi_profiles import p,profile
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM

PATH="/org/freedesktop/NetworkManager/Settings/91"
ID="01000000-0000-4000-8000-000000000091"
def key(seed):return base64.b64encode(bytes([seed])*32).decode()
A,B,C=key(1),key(2),key(3)
PRIVATE,PSK=key(7),key(8)
def v(sig,value):return GLib.Variant(sig,value)
def peer(k,flags=4):
    return {"public-key":v("s",k),"allowed-ips":v("as",["192.0.2.0/24"]),
            "endpoint":v("s","example.invalid:51820"),"persistent-keepalive":v("u",25),
            "preshared-key-flags":v("u",flags)}
def fixture():
    s=profile("802-3-ethernet")
    c=s["connection"];c["uuid"]=v("s",ID);c["type"]=v("s","wireguard");c["id"]=v("s","Fixture WireGuard")
    c["interface-name"]=v("s","wg-fixture");s.pop("802-3-ethernet")
    s["ipv4"]={"method":v("s","disabled")};s["ipv6"]={"method":v("s","disabled")}
    s["wireguard"]={"private-key-flags":v("u",0),"listen-port":v("u",51820),"mtu":v("u",1420),"peer-routes":v("b",True),"peers":v("aa{sv}",[peer(A,0),peer(B)])}
    assert NM.SimpleConnection.new_from_dbus(p.encode(s)).verify()
    return s

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={"data":fixture(),"version":91,"secret":{A:PSK,"private":PRIVATE}}
    def methods(conn,sender,path,interface,name,args,inv):
        try:
            if name=="ListConnections":out=v("(ao)",([PATH],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state["data"]))
            elif name=="Update2":
                mapping=p.groups(args.get_child_value(0));flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack()
                assert path==PATH and opts=={"version-id":state["version"]}
                assert NM.SimpleConnection.new_from_dbus(p.encode(mapping)).verify()
                g=mapping["wireguard"];peers=p.wg_link.peer_rows(g)
                if state["version"]==91:
                    assert flags==65 and "private-key" not in g and all("preshared-key" not in row for row in peers)
                    assert p.value(g,"listen-port")==0 and p.value(g,"fwmark")==123 and p.value(g,"peer-routes") is False
                    assert [p.value(row,"public-key") for row in peers]==[A,C]
                    assert p.value(peers[0],"preshared-key-flags")==0
                    assert state["secret"]=={A:PSK,"private":PRIVATE}
                elif state["version"]==92:
                    assert flags==97 and p.value(g,"private-key")==key(9) and p.value(peers[0],"preshared-key")==key(10)
                    # Simulate NM storing new credentials without exposing them.
                    g.pop("private-key");peers[0].pop("preshared-key")
                    g["peers"]=v("aa{sv}",peers)
                    state["secret"]={A:key(10),"private":key(9)}
                else:raise AssertionError("unexpected write")
                state["version"]+=1;state["data"]=mapping;out=v("(a{sv})",({},))
            else:raise AssertionError("activation, GetSecrets and unrelated commands refused")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic wire assertion")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state["version"])
        if name=="ActiveConnections":return v("ao",[])
        return None
    for path,info in [(p.ROOT,iface(p.NM_NAME,props=prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t")))]:
        bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
    # A synthetic provider may return secret fields despite GetSettings's
    # documented omission. Even unrelated Gear edits must not echo them.
    observed=fixture()
    observed["wireguard"]["private-key"]=v("s",PRIVATE)
    peers=p.wg_link.peer_rows(observed["wireguard"]);peers[0]["preshared-key"]=v("s",PSK)
    observed["wireguard"]["peers"]=v("aa{sv}",peers)
    compiled=p.groups(p.compile_edit(observed,{"name":"Fixture revised"}))
    assert "private-key" not in compiled["wireguard"]
    assert all("preshared-key" not in row for row in p.wg_link.peer_rows(compiled["wireguard"]))
    def peer_draft(k,original="",**extra):return dict(originalKey=original,publicKey=k,allowedIps=["192.0.2.0/24"],endpoint="example.invalid:51820",keepalive=25,**extra)
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0];address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as tmp:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=tmp)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(req):
                r=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                for secret in (PRIVATE,PSK,key(9),key(10)):assert secret not in r.stdout and secret not in r.stderr
                return json.loads(r.stdout)
            inv=cli({"action":"list","type":"wireguard"});assert inv["ok"],inv
            row=inv["profiles"][0];assert row["link"]["peers"][0]["publicKey"]==A and row["link"]["peers"][0]["presharedKeyFlags"]==0
            req={k:row[k] for k in ("id","version","owner","path")}
            def edit(link):return cli({**req,"action":"edit","draft":{"link":link}})
            for invalid in ({"privateKey":key(9)},{"peers":[peer_draft(A,A,presharedKey=key(10))]},
                            {"peers":[peer_draft(A,A),peer_draft(A,A)]},{"listenPort":65536},{"peers":[peer_draft(C,A)]}):
                assert not edit(invalid)["ok"]
            assert not cli({**req,"action":"activate","device":"/fixture"})["ok"]
            saved=edit({"listenPort":0,"fwmark":123,"mtu":1400,"peerRoutes":False,"peers":[peer_draft(A,A),peer_draft(C)]})
            assert saved["ok"],saved
            assert saved["profile"]["version"]=="92" and [x["publicKey"] for x in saved["profile"]["link"]["peers"]]==[A,C]
            assert not edit({"mtu":1200})["ok"]
            req={k:saved["profile"][k] for k in ("id","version","owner","path")}
            saved=edit({"privateKey":key(9),"peers":[peer_draft(A,A,presharedKey=key(10)),peer_draft(C,C)]})
            assert saved["ok"],saved
            cold=cli({"action":"list","type":"wireguard"})["profiles"][0]
            assert cold["version"]=="93" and cold["link"]==saved["profile"]["link"]
            print("NETWORK_WIREGUARD_WIRE_PASS // private bus, no GetSecrets/activation, typed peers, guarded complete replacement, cold readback")
    finally:
        if service:service.terminate();service.wait(timeout=3)
        daemon.terminate();daemon.wait(timeout=3)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
