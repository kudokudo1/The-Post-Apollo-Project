"""Exact NM GetSettings activation timestamp inventory on a private D-Bus."""
import json, os, select, subprocess, sys, tempfile
from pathlib import Path
from test_wifi_profiles import p, profile, v
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib
T=1760000000
PATHS=[p.ROOT+"/Settings/"+str(i+1) for i in range(10)]
ACTIVE=p.ROOT+"/ActiveConnection/1"
def uid(i):return f"01000000-0000-4000-8000-{i+1:012d}"
def fixture(i):
    kind=["802-11-wireless","802-3-ethernet","bluetooth","vpn","802-3-ethernet","802-11-wireless","802-11-wireless","802-11-wireless","802-11-wireless","802-11-wireless"][i]
    doc=profile(kind);c=doc["connection"];c["uuid"]=v("s",uid(4) if i==9 else uid(i));c["id"]=v("s",f"Fixture {i}")
    stamp=[T+50,T+100,T+100,T+75,T+1,0,T+200,T+300,0,0][i]
    if i!=8:c["timestamp"]=v("t",stamp)
    if i==3:doc["vpn"]={"service-type":v("s","org.freedesktop.NetworkManager.openconnect"),"data":v("a{ss}",{"protocol":"gp","gateway":"fictional-private-vpn-address"})}
    if i==6:doc["user"]={"data":v("a{ss}",{p.quarantine.MARKER:"invalid-but-must-exclude"})}
    return doc
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    docs={path:fixture(i) for i,path in enumerate(PATHS)}
    def call(conn,sender,path,interface,name,args,inv):
        if name=="ListConnections":out=v("(ao)",(list(reversed(PATHS)),))
        elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(docs[path]))
        else:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Refused","no mutation/hardware observation");return
        inv.return_value(out)
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",7)
        if name=="ActiveConnections":return v("ao",[ACTIVE])
        if name=="Connection":return v("o",PATHS[0])
    objects=[(p.ROOT,iface(p.NM_NAME,props=prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",)))),
        (ACTIVE,iface(p.NM_NAME+".Connection.Active",props=prop("Connection","o")))]
    for path in PATHS:objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t"))))
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);server=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0];address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as root:
            store=p.quarantine.Store(root)
            record={"id":uid(7),"path":PATHS[7],"owner":":1.23","bus":"a"*32,"token":"b"*32,"autoconnect":False,"interface":None,"quarantineInterface":"pa-trash-abc123","digest":"c"*64,"originalDigest":"d"*64,"version":"7","phase":"pending"}
            store.save({uid(7):record});before=store.path.read_bytes()
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=root)
            server=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([server.stdout],[],[],5)[0] and server.stdout.readline().strip()=="READY"
            def cli(req):
                done=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,check=True,timeout=15,env=env)
                assert "fictional-private-vpn-address" not in done.stdout+done.stderr
                return json.loads(done.stdout)
            result=cli({"action":"read-type","type":"last-used"})
            assert result["ok"] and result["type"]=="last-used" and result["devices"]==[]
            rows=result["savedProfiles"];assert [r["id"] for r in rows]==[uid(i) for i in (1,2,3,0,4)],rows
            assert [r["timestamp"] for r in rows]==[T+100,T+100,T+75,T+50,T+1]
            assert result["trashExcludedCount"]==2 and result["unavailableTimeCount"]==3
            assert rows[0]["editable"] and rows[0]["profileType"]=="ethernet" and rows[0]["path"]==PATHS[1]
            assert rows[1]["editable"] and rows[1]["profileType"]=="bluetooth"
            assert rows[2]["modeId"]=="vpn-gp" and rows[2]["editable"]==bool(p.vpn_read.capabilities("vpn-gp")["editorPresent"] and p.vpn_read.capabilities("vpn-gp")["protocolAvailable"])
            assert rows[3]["active"] and rows[3]["editable"]
            assert not rows[4]["editable"] # duplicate UUID even though other timestamp unavailable
            assert all(set(r)=={"id","path","owner","version","name","nativeType","modeId","profileType","timestamp","active","editable","favoriteEligible"} for r in rows)
            favorites=cli({"action":"read-type","type":"favorites"})
            assert favorites["ok"] and favorites["type"]=="favorites" and len(favorites["savedProfiles"])==8
            saved_rows=favorites["savedProfiles"]
            assert next(r for r in saved_rows if r["id"]==uid(5))["timestamp"] is None
            assert len([r for r in saved_rows if r["id"]==uid(4) and not r["favoriteEligible"]])==2
            assert not any(r["id"] in {uid(6),uid(7)} for r in saved_rows)
            assert cli({"action":"read-type","type":"last-used"})["savedProfiles"]==rows
            assert not cli({"action":"read-type","type":"last-used","draft":{}})["ok"]
            assert not cli({"action":"list","type":"last-used"})["ok"]
            assert store.path.read_bytes()==before and not (store.directory/"lock").exists()
        print("NETWORK_LAST_USED_WIRE_PASS")
    finally:
        if server:server.terminate();server.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
