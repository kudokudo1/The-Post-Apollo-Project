"""Real native libnm and Gio private D-Bus access point receipts."""
import json,os,select,subprocess,sys,tempfile
from test_wifi_profiles import p
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM

def v(t,x):return GLib.Variant(t,x)
DEV=p.ROOT+"/Devices/7"; BAD=p.ROOT+"/Devices/8"
PROFILE=p.ROOT+"/Settings/1";ACTIVE=p.ROOT+"/ActiveConnection/1"
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    rows={}; active=[]
    def props(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",1)
        if name=="ActiveConnections":return v("ao",active)
        if name in {"WirelessEnabled","WirelessHardwareEnabled","Managed"}:return v("b",True)
        if name=="DeviceType":return v("u",2)
        if name=="Interface":return v("s","wifi-fixture" if path==DEV else "wifi-no-ap")
        if name=="ActiveConnection":return v("o",ACTIVE if active and path==DEV else "/")
        if name=="PermHwAddress":return v("s","02:00:00:00:00:07" if path==DEV else "02:00:00:00:00:08")
        if name=="WirelessCapabilities":return v("u",104 if path==DEV else 40)
        if name=="State":return v("u",2)
        if name=="Connection":return v("o",PROFILE)
    def call(conn,sender,path,interface,name,args,reply):
        try:
            if name=="GetDevices":out=v("(ao)",([DEV,BAD],))
            elif name=="ListConnections":out=v("(ao)",(list(rows),))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(rows[path]))
            elif name=="AddConnection2":
                assert not rows and not active and args.get_child_value(1).unpack()==33
                data=p.groups(args.get_child_value(0));c=data["connection"];w=data["802-11-wireless"];sec=data["802-11-wireless-security"]
                assert not p.value(c,"autoconnect") and p.value(c,"interface-name")=="wifi-fixture" and p.value(w,"mode")=="ap" and p.value(w,"ssid")==list(b"Fixture AP")
                assert p.value(sec,"proto")==["rsn"] and p.value(sec,"key-mgmt")=="wpa-psk" and p.value(sec,"psk")=="fixture-only"
                assert p.value(data["ipv4"],"method")=="shared"
                conn=NM.SimpleConnection.new_from_dbus(p.encode(data));assert conn.verify() and conn.verify_secrets()
                rows[PROFILE]=p.groups(conn.to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET))
                bus.register_object(PROFILE,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t")),call,props,None)
                out=v("(oa{sv})",(PROFILE,{}))
            elif name=="ActivateConnection":
                assert args.unpack()==(PROFILE,DEV,"/") and not active
                active.append(ACTIVE);out=v("(o)",(ACTIVE,))
            elif name=="DeactivateConnection":
                assert args.unpack()==(ACTIVE,) and active==[ACTIVE]
                active.clear();out=v("()",())
            else:raise AssertionError(name)
            reply.return_value(out)
        except Exception as e:
            print(type(e).__name__,str(e),file=sys.stderr,flush=True)
            reply.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic assertion")
    bus.register_object(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",))+method("ActivateConnection",("o","o","o"),("o",))+method("DeactivateConnection",("o",),()),prop("ActiveConnections","ao")+prop("WirelessEnabled","b")+prop("WirelessHardwareEnabled","b")),call,props,None)
    bus.register_object(p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))+method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}"))),call,props,None)
    for path in (DEV,BAD):
        bus.register_object(path,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Interface","s")+prop("Managed","b")+prop("ActiveConnection","o")),call,props,None)
        bus.register_object(path,iface(p.NM_NAME+".Device.Wireless",props=prop("PermHwAddress","s")+prop("WirelessCapabilities","u")),call,props,None)
    bus.register_object(ACTIVE,iface(p.NM_NAME+".Connection.Active",props=prop("Connection","o")+prop("State","u")),call,props,None)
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
                proc=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(req)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                assert "fixture-only" not in proc.stdout+proc.stderr
                return json.loads(proc.stdout)
            inv=cli({"action":"hotspot-list"});assert inv["ok"] and not inv["profiles"]
            good,bad=inv["devices"];assert good["hotspotCapable"] and not bad["hotspotCapable"]
            def identity(d):return {k:d[k] for k in ("path","name","permanentMac")}
            request={"action":"hotspot-create","owner":inv["owner"],"adapter":identity(good),"ssid":"Fixture AP","security":"wpa-psk","password":"fixture-only"}
            assert not cli(dict(request,adapter=identity(bad)))["ok"]
            assert not cli(dict(request,adapter=dict(identity(good),permanentMac="02:00:00:00:00:09")))["ok"]
            assert not cli(dict(request,security="sae"))["ok"]
            result=cli(request);assert result["ok"],result
            row=result["profile"];assert not row["active"] and row["state"]=="INACTIVE" and row["adapters"]==[DEV]
            assert cli({"action":"list","type":"wifi"})["profiles"][0]["accessPoint"] is True
            assert cli({"action":"hotspot-list"})["profiles"]==[row]
            receipt={k:row[k] for k in ("id","owner","path","version")}
            start={"action":"hotspot-start",**receipt,"adapter":identity(good)}
            assert not cli(dict(start,version="99"))["ok"]
            assert not cli({"action":"activate",**receipt,"device":DEV})["ok"]
            active=cli(start);assert active["ok"],active
            assert active["profile"]["state"]=="ACTIVE" and active["profile"]["active"]
            assert not cli(start)["ok"]
            assert not cli({"action":"hotspot-stop",**receipt,"confirmed":False})["ok"]
            stopped=cli({"action":"hotspot-stop",**receipt,"confirmed":True});assert stopped["ok"] and stopped["profile"]["state"]=="INACTIVE",stopped
            assert cli({"action":"hotspot-list"})["profiles"]==[row]
            print("HOTSPOT_WIRE_PASS")
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":
    serve() if "--serve" in sys.argv else run()
