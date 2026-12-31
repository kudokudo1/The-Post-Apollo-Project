"""Real installed libnm and private Gio D-Bus Bond/port owner; no host mutation."""
import json,os,select,subprocess,sys,tempfile
from test_bond_profile_wire import p,v,fixture,PATH
PORT='/org/freedesktop/NetworkManager/Settings/92'
DEV='/org/freedesktop/NetworkManager/Devices/10'
MAC='02:11:22:33:44:55'
def add_draft():return {'devicePath':DEV,'deviceName':'fixture-eth','deviceMac':MAC,'name':'New bond port','mtu':1500}
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    state={PATH:(fixture(),42)}
    def methods(conn,sender,path,interface,name,args,inv):
        try:
            if name=="ListConnections":out=v("(ao)",(list(state),))
            elif name=="GetDevices":out=v("(ao)",([DEV],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(state[path][0]))
            elif name=="AddConnection2":
                assert path==p.ROOT+"/Settings" and args.get_child_value(1).unpack()==33 and PORT not in state
                s=p.groups(args.get_child_value(0));assert NM.SimpleConnection.new_from_dbus(p.encode(s)).verify();assert p.value(s["connection"],"controller")==p.value(state[PATH][0]["connection"],"uuid") and p.value(s["connection"],"autoconnect") is False and p.value(s["connection"],"port-type")=="bond"
                state[PORT]=(s,1);out=v("(oa{sv})",(PORT,{}))
            elif name=="Update2":
                s=p.groups(args.get_child_value(0));version=state[path][1];flags=args.get_child_value(1).unpack();opts=args.get_child_value(2).unpack();assert opts=={"version-id":version} and NM.SimpleConnection.new_from_dbus(p.encode(s)).verify()
                if path==PATH:assert flags==65 and p.value(s["802-3-ethernet"],"mtu")==9000
                else:
                    assert flags==97 and p.value(s["connection"],"uuid")==p.value(state[PORT][0]["connection"],"uuid")
                    if version==1:assert p.value(s["802-3-ethernet"],"mtu")==1600 and p.value(s["connection"],"controller")
                    else:assert version==2 and not p.value(s["connection"],"controller","") and not p.value(s["connection"],"autoconnect",True) and not p.value(s["connection"],"port-type","")
                state[path]=(s,version+1);out=v("(a{sv})",({},))
            else:raise AssertionError("unexpected method (no activation, Delete, or GetSecrets)")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic bond wire assertion")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",state[path][1])
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",1)
        if name=="Managed":return v("b",True)
        if name=="Interface":return v("s","fixture-eth")
        if name=="ActiveConnection":return v("o","/")
        if name=="PermHwAddress":return v("s",MAC)
        return None
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))+method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}")))),
        (DEV,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o"))),
        (DEV,iface(p.NM_NAME+".Device.Wired",props=prop("PermHwAddress","s")))]
    objects.extend((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t"))) for path in (PATH,PORT))
    for path,info in objects:bus.register_object(path,info,methods,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0];address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as data:
            env={**os.environ,"DBUS_SYSTEM_BUS_ADDRESS":address,"XDG_DATA_HOME":data}
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env);assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(req):return json.loads(subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=env,check=True,timeout=20).stdout)
            def receipt(row):return {k:row[k] for k in ("id","version","owner","path")}
            inv=cli({"action":"list","type":"bond"});assert inv["ok"],inv;parent=inv["profiles"][0];assert len(inv["devices"])==1 and parent["members"]==[]
            saved=cli({**receipt(parent),"action":"edit","draft":{"link":{"mtu":9000}}});assert saved["ok"],saved;parent=saved["profile"]
            req={**receipt(parent),"action":"controller-member"}
            added=cli({**req,"operation":"add","draft":add_draft()});assert added["ok"],added;port=added["profile"]["members"][0]
            edit=cli({**req,"operation":"edit","member":receipt(port),"draft":{"name":"Edited exact port","mtu":1600}});assert edit["ok"],edit;new=edit["profile"]["members"][0];assert new["id"]==port["id"] and new["version"]=="2"
            assert not cli({**req,"operation":"detach","member":receipt(port),"draft":{"confirmed":True}})["ok"]
            detach=cli({**req,"operation":"detach","member":receipt(new),"draft":{"confirmed":True}});assert detach["ok"],detach;assert detach["profile"]["members"]==[] and detach["member"]["id"]==port["id"]
            assert cli({"action":"list","type":"bond"})["profiles"][0]["members"]==[]
            ethernet=cli({"action":"list","type":"ethernet"})["profiles"];assert any(r["id"]==port["id"] and not r["autoconnect"] for r in ethernet)
            print("NETWORK_BOND_MEMBERS_WIRE_PASS // native libnm, version checks, block-autoconnect, exact create/edit/detach, cold readback")
    finally:
        if service:service.terminate();service.wait(timeout=3)
        daemon.terminate();daemon.wait(timeout=3)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()

