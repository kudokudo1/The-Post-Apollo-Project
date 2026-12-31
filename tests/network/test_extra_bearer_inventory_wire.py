"""Private actual Gio D-Bus read-only inventory for additional NM bearers."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, profile, v
from gi.repository import Gio, GLib, NM
from test_wifi_profile_wire import iface, method, prop

VIRTUAL=("bond","bridge","ip-tunnel","macsec","team","vlan","wireguard")
KINDS=("infiniband","gsm","cdma","pppoe","adsl","802-3-ethernet")+VIRTUAL
PATHS=[p.ROOT+"/Settings/"+str(i+1) for i in range(len(KINDS))]
DEVICES=[p.ROOT+"/Devices/"+str(i+1) for i in range(6+len(VIRTUAL))]
ACTIVE=[p.ROOT+"/ActiveConnection/"+str(i+1) for i in range(2)]
TYPES=[NM.DeviceType.INFINIBAND,NM.DeviceType.MODEM,NM.DeviceType.ADSL,NM.DeviceType.PPP,NM.DeviceType.PPP,NM.DeviceType.ETHERNET,NM.DeviceType.BOND,NM.DeviceType.BRIDGE,NM.DeviceType.IP_TUNNEL,NM.DeviceType.MACSEC,NM.DeviceType.TEAM,NM.DeviceType.VLAN,NM.DeviceType.WIREGUARD]
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    settings={}
    for i,kind in enumerate(KINDS):
        doc=profile(kind)
        doc["connection"]["uuid"]=v("s",f"01000000-0000-4000-8000-{i+1:012d}")
        doc["connection"]["id"]=v("s",f"Fixture {kind}")
        if kind=="gsm":doc["gsm"]={"password":v("s","fictional-not-for-inventory"),"apn":v("s","fixture")}
        if kind=="wireguard":doc["wireguard"]={"private-key":v("s","fictional-not-for-inventory-wireguard")}
        settings[PATHS[i]]=doc
    def call(conn,sender,path,interface,name,args,inv):
        if name=="GetDevices":out=v("(ao)",(DEVICES,))
        elif name=="ListConnections":out=v("(ao)",(PATHS,))
        elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(settings[path]))
        else:
            inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Refused","no mutation admitted")
            return
        inv.return_value(out)
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",9)
        if name=="ActiveConnections":return v("ao",ACTIVE)
        if name=="Connection":return v("o",PATHS[3] if path==ACTIVE[0] else PATHS[1])
        i=DEVICES.index(path)
        if name=="DeviceType":return v("u",int(TYPES[i]))
        if name=="Interface":return v("s",f"fixture-{i}")
        if name=="Managed":return v("b",i!=2)
        if name=="State":return v("u",100 if i in {1,3} else 30)
        if name=="ActiveConnection":return v("o",ACTIVE[0] if i==3 else ACTIVE[1] if i==4 else "/")
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),
             (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))))]
    for path in PATHS:objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t"))))
    for path in DEVICES:objects.append((path,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Interface","s")+prop("Managed","b")+prop("State","u")+prop("ActiveConnection","o"))))
    for path in ACTIVE:objects.append((path,iface(p.NM_NAME+".Connection.Active",props=prop("Connection","o"))))
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True)
    server=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as root:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=root)
            server=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([server.stdout],[],[],5)[0] and server.stdout.readline().strip()=="READY"
            def cli(req):
                done=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,check=True,timeout=15,env=env)
                assert "fictional-not-for-inventory" not in done.stdout+done.stderr
                return json.loads(done.stdout)
            for mode,types,devices in (("infiniband",{"infiniband"},{0}),("mobile",{"gsm","cdma"},{1}),("dsl",{"pppoe","adsl"},{2,3}))+tuple((k,{k},{i+6}) for i,k in enumerate(VIRTUAL)):
                result=cli({"action":"read-type","type":mode})
                assert result["ok"] and result["type"]==mode,result
                assert {r["nativeType"] for r in result["savedProfiles"]}==types,result
                assert {r["path"] for r in result["devices"]}=={DEVICES[i] for i in devices},result
                assert all(r["activated"]==(r["path"] in {DEVICES[1],DEVICES[3]}) for r in result["devices"])
            assert not cli({"action":"read-type","type":"wifi"})["ok"]
            assert not cli({"action":"read-type","type":"mobile","draft":{}})["ok"]
            assert not cli({"action":"list","type":"mobile"})["ok"] # legacy mutation owner remains unaffected
            for k in VIRTUAL:
                listed=cli({"action":"list","type":k})
                if k in {"bridge","wireguard"}:
                    assert listed["ok"] and all(row["type"]==k for row in listed["profiles"]),listed
                else:assert not listed["ok"]
            assert os.listdir(root)==[] # no trash receipt creation or local write
        print("NETWORK_EXTRA_BEARER_WIRE_PASS")
    finally:
        if server:server.terminate();server.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)

if __name__=="__main__":serve() if "--serve" in sys.argv else run()
