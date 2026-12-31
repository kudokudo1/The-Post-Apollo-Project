"""Real libnm + private D-Bus inactive profile creation; never system service."""
import json,os,select,subprocess,sys,tempfile
from test_wifi_profiles import p
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
def v(t,x):return GLib.Variant(t,x)
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    rows={}
    def props(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",1)
        if name=="ActiveConnections":return v("ao",[])
    def call(conn,sender,path,interface,name,args,reply):
        try:
            if name=="ListConnections":out=v("(ao)",(list(rows),))
            elif name=="GetDevices":out=v("(ao)",([],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(rows[path]))
            elif name=="AddConnection2":
                assert args.get_child_value(1).unpack()==33 and args.get_child_value(2).unpack()=={}
                data=p.groups(args.get_child_value(0))
                assert not p.value(data["connection"],"autoconnect")
                assert NM.SimpleConnection.new_from_dbus(p.encode(data)).verify()
                newpath=p.ROOT+"/Settings/"+str(len(rows)+1)
                for k in ("password","password-flags"):
                    if k=="password":data.get("pppoe",{}).pop(k,None)
                rows[newpath]=data
                bus.register_object(newpath,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t")),call,props,None)
                out=v("(oa{sv})",(newpath,{}))
            else:raise AssertionError("unsupported or activation action")
            reply.return_value(out)
        except Exception:reply.return_dbus_error("org.freedesktop.NetworkManager.Error.Fixture","synthetic assertion")
    bus.register_object(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao")),call,props,None)
    bus.register_object(p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))+method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}"))),call,props,None)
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
            for kind in ("infiniband","dsl","bond","bridge"):
                prep=cli({"action":"prepare-create","type":kind});assert prep["ok"],prep
                row=prep["template"];assert row["newDraft"] and "id" not in row and not row["autoconnect"]
                assert cli({"action":"list","type":kind})["profiles"]==[]
                draft={"name":row["name"],"autoconnect":False,"priority":0}
                if kind in ("bond","bridge"):draft["link"]={"interfaceName":row["link"]["interfaceName"]}
                if kind=="dsl":
                    bad=cli({"action":"create-profile","type":kind,"owner":prep["owner"],"draft":draft});assert not bad["ok"] and bad["notWritten"],bad
                    draft["dsl"]={"username":"synthetic@fixture","password":"fixture-only"}
                req={"action":"create-profile","type":kind,"owner":prep["owner"],"draft":draft}
                bad=cli({**req,"owner":":0.0"});assert not bad["ok"] and bad["notWritten"],bad
                bad=cli({**req,"draft":{**draft,"autoconnect":True}});assert not bad["ok"] and bad["notWritten"],bad
                saved=cli(req);assert saved["ok"],saved
                actual=saved["profile"];assert actual["type"]==kind and not actual["active"] and not actual["autoconnect"] and actual["version"]=="1"
                cold=cli({"action":"list","type":kind});assert cold["profiles"]==[actual],cold
                bad=cli(req);assert not bad["ok"] and bad["notWritten"],bad
                assert cli({"action":"list","type":kind})["profiles"]==[actual]
            print("NETWORK_CREATE_WIRE_PASS // actual AddConnection2 flags33, cancel/preflight, typed four profiles, cold readback, no activation")
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
