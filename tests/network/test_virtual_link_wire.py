"""Private actual Gio and libnm verification of virtual link parent and settings."""
import json,os,select,subprocess,sys,tempfile
from test_wifi_profiles import p,profile,v
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
TUN=p.ROOT+"/Settings/31";VLAN=p.ROOT+"/Settings/32";PARENT=p.ROOT+"/Settings/33";DEV=p.ROOT+"/Devices/9"
TUN_ID="01000000-0000-4000-8000-000000000031";VLAN_ID="01000000-0000-4000-8000-000000000032";PARENT_ID="01000000-0000-4000-8000-000000000033"
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    data={}
    for path,uid,kind,name in ((TUN,TUN_ID,"ip-tunnel","tunnel0"),(VLAN,VLAN_ID,"vlan","vlan0"),(PARENT,PARENT_ID,"802-3-ethernet","eth-fixture")):
        doc=profile(kind);doc["connection"].update(uuid=v("s",uid),id=v("s",name),**{"interface-name":v("s",name)})
        data[path]=doc
    data[TUN]["ip-tunnel"]={"mode":v("u",2),"local":v("s","192.0.2.1"),"remote":v("s","192.0.2.2"),"ttl":v("u",20)}
    data[VLAN]["vlan"]={"parent":v("s","eth-fixture"),"id":v("u",100),"flags":v("u",1),"protocol":v("s","802.1ad"),"ingress-priority-map":v("as",["1:2"])}
    data[VLAN]["802-3-ethernet"]={"mtu":v("u",1400)}
    for doc in data.values():doc["ipv6"]["dns-search"]=v("as",["preserve.example"])
    versions={TUN:9,VLAN:10,PARENT:11}
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="GetDevices":out=v("(ao)",([DEV],))
            elif name=="ListConnections":out=v("(ao)",([TUN,VLAN,PARENT],))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(data[path]))
            elif name=="Update2":
                assert path in {TUN,VLAN};doc=p.groups(args.get_child_value(0));assert args.get_child_value(1).unpack()==65 and args.get_child_value(2).unpack()=={"version-id":versions[path]}
                assert NM.SimpleConnection.new_from_dbus(p.encode(doc)).verify()
                assert p.value(doc["ipv6"],"dns-search")==["preserve.example"]
                if path==TUN:
                    g=doc["ip-tunnel"];assert p.value(g,"mode")==8 and g["mode"].get_type_string()=="u"
                    assert p.value(g,"parent")==PARENT_ID and p.value(g,"local")=="2001:db8::1" and p.value(g,"remote")=="2001:db8::2"
                    assert p.value(g,"input-key")=="42" and p.value(g,"output-key")=="43" and p.value(g,"ttl")==20 and p.value(g,"mtu")==1400
                else:
                    g=doc["vlan"];assert p.value(g,"id")==4094 and p.value(g,"flags")==15 and g["flags"].get_type_string()=="u"
                    assert p.value(g,"parent")==PARENT_ID and p.value(g,"protocol")=="802.1ad" and p.value(g,"ingress-priority-map")==["1:2"]
                    assert p.value(doc["802-3-ethernet"],"mtu")==1600 and p.value(doc["802-3-ethernet"],"assigned-mac-address")=="02:01:02:03:04:05"
                data[path]=doc;versions[path]+=1;out=v("(a{sv})",({},))
            else:raise AssertionError("no activation admitted")
            inv.return_value(out)
        except Exception:inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","private virtual-link witness rejected")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",versions[path])
        if name=="ActiveConnections":return v("ao",[])
        if name=="DeviceType":return v("u",int(NM.DeviceType.ETHERNET))
        if name=="Interface":return v("s","eth-fixture")
        if name=="Managed":return v("b",True)
        if name=="ActiveConnection":return v("o","/")
    objects=[(p.ROOT,iface(p.NM_NAME,method("GetDevices",(),("ao",)),prop("ActiveConnections","ao"))),(p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))))]
    for path in data:objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t"))))
    objects.append((DEV,iface(p.NM_NAME+".Device",props=prop("DeviceType","u")+prop("Interface","s")+prop("Managed","b")+prop("ActiveConnection","o"))))
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def validate_modes():
    for mode in range(1,10):
        doc=profile("ip-tunnel");doc["connection"]["interface-name"]=v("s","fixture-tunnel")
        doc["ip-tunnel"]={"mode":v("u",2),"remote":v("s","192.0.2.2")}
        addr="2001:db8::2" if mode in {6,7,8,9} else "192.0.2.2"
        draft={"mode":mode,"remote":addr}
        if mode in {2,5,8,9}:draft["inputKey"]="4294967295"
        actual=p.compile_edit(doc,{"link":draft})
        assert NM.SimpleConnection.new_from_dbus(actual).verify(),mode
def run():
    validate_modes()
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        with tempfile.TemporaryDirectory() as root:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=daemon.stdout.readline().strip(),XDG_DATA_HOME=root)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            def cli(request):
                proc=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(request)+"\n",capture_output=True,text=True,env=env,check=True,timeout=15)
                return json.loads(proc.stdout)
            results={}
            for kind in ("ip-tunnel","vlan"):
                result=cli({"action":"list","type":kind});assert result["ok"] and len(result["profiles"])==1,result
                assert any(r["id"]=="eth-fixture" and r["kind"]=="device" for r in result["parentChoices"])
                assert any(r["id"]==PARENT_ID and r["kind"]=="profile" and r["version"]=="11" for r in result["parentChoices"])
                results[kind]=result["profiles"][0]
            parent={"parent":PARENT_ID,"parentPath":PARENT,"parentKind":"profile","parentVersion":"11"}
            row=results["ip-tunnel"];req={k:row[k] for k in ("owner","id","path","version")}
            d={**parent,"interfaceName":"tunnel7","mode":8,"local":"2001:db8::1","remote":"2001:db8::2","inputKey":"42","outputKey":"43","mtu":1400}
            for bad in ({**d,"parentVersion":"10"},{**d,"parent":TUN_ID,"parentPath":TUN,"parentVersion":"9"},{**d,"mode":1},{**d,"inputKey":"4294967296"}):
                assert not cli({**req,"action":"edit","draft":{"link":bad}})["ok"]
            saved=cli({**req,"action":"edit","draft":{"link":d}});assert saved["ok"] and saved["profile"]["link"]["parent"]==PARENT_ID,saved
            row=results["vlan"];req={k:row[k] for k in ("owner","id","path","version")}
            d={**parent,"interfaceName":"vlan4094","id":4094,"flags":15,"clonedMac":"02:01:02:03:04:05","mtu":1600}
            assert not cli({**req,"action":"edit","draft":{"link":{**d,"id":4095}}})["ok"]
            saved=cli({**req,"action":"edit","draft":{"link":d}});assert saved["ok"] and saved["profile"]["link"]["id"]==4094 and saved["profile"]["link"]["flags"]==15,saved
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
    print("NETWORK_VIRTUAL_LINK_WIRE_PASS")
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
