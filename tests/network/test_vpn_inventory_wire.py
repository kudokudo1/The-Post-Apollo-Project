"""Actual private NetworkManager wire; only service/protocol/name projection."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, v
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib
from vpn_inventory import MODES, PREFIX, capabilities, mode_for, parse_protocol_support
MODES_LIST=list(MODES)
PATHS=[p.ROOT+"/Settings/"+str(i+1) for i in range(len(MODES)+2)]
ACTIVE=p.ROOT+"/ActiveConnection/1"
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    docs={}
    for i,kind in enumerate(MODES_LIST+["legacy-default","unknown"]):
        plug,proto=MODES.get(kind,("openconnect","unsupported-future"))
        data={"gateway":"fictional-vpn-private-address","cookie":"fictional-vpn-secret","username":"fictional-vpn-private-user"}
        if proto and kind!="legacy-default":data["protocol"]=proto
        docs[PATHS[i]]={"connection":{"id":v("s","Fixture "+kind),"uuid":v("s",f"01000000-0000-4000-8000-{i+1:012d}"),"type":v("s","vpn")},
                       "vpn":{"service-type":v("s",PREFIX+plug),"data":v("a{ss}",data)}}
    def call(conn,sender,path,interface,name,args,inv):
        if name=="ListConnections":out=v("(ao)",(PATHS,))
        elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(docs[path]))
        else:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Refused","read-only fixture");return
        inv.return_value(out)
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",7)
        if name=="ActiveConnections":return v("ao",[ACTIVE])
        if name=="Connection":return v("o",PATHS[2])
    objects=[(p.ROOT,iface(p.NM_NAME,props=prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (ACTIVE,iface(p.NM_NAME+".Connection.Active",props=prop("Connection","o")))]
    for path in PATHS:objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t"))))
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
    assert parse_protocol_support("Supported protocols: anyconnect (default), gp, unknown, f5")=={"anyconnect","gp","f5"}
    assert mode_for(PREFIX+"openconnect",{})=="vpn-anyconnect"
    assert mode_for(PREFIX+"openconnect",{"protocol":"UNRECOGNIZED"}) is None
    assert not capabilities("vpn-gp",lambda plugin:None,lambda:{"gp"})["protocolAvailable"]
    assert not capabilities("vpn-gp",lambda plugin:{"editorPresent":True},lambda:{"nc"})["protocolAvailable"]
    assert capabilities("vpn-gp",lambda plugin:{"editorPresent":True},lambda:{"gp"})["protocolAvailable"]
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);server=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as root:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=root)
            server=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([server.stdout],[],[],5)[0] and server.stdout.readline().strip()=="READY"
            def cli(req):
                done=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,check=True,timeout=15,env=env)
                assert "fictional-vpn-" not in done.stdout+done.stderr and "unsupported-future" not in done.stdout+done.stderr
                return json.loads(done.stdout)
            for mode,(plugin,protocol) in MODES.items():
                result=cli({"action":"read-type","type":mode})
                assert result["ok"] and result["type"]==mode and result["devices"]==[],result
                assert {r["name"] for r in result["savedProfiles"]}==({"Fixture "+mode,"Fixture legacy-default"} if mode=="vpn-anyconnect" else {"Fixture "+mode})
                assert result["plugin"]==capabilities(mode)
                assert all(r["active"]==(mode=="vpn-gp") for r in result["savedProfiles"])
                assert result["unclassifiedCount"]==(1 if plugin=="openconnect" else 0)
                assert set(result["savedProfiles"][0])=={"id","name","nativeType","active","path","owner","version","editable"}
                assert not cli({"action":"list","type":mode})["ok"] # no generic mutation owner
            assert not cli({"action":"read-type","type":"vpn-unknown"})["ok"]
            assert not cli({"action":"read-type","type":"vpn-gp","draft":{}})["ok"]
            assert os.listdir(root)==[]
        print("NETWORK_VPN_INVENTORY_WIRE_PASS")
    finally:
        if server:server.terminate();server.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
