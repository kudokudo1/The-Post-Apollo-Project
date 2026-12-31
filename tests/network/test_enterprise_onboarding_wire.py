"""Native libnm + private NM D-Bus: explicit first-time enterprise activation."""
import json, os, select, subprocess, sys, tempfile
from test_wifi_profiles import p, profile, v
from test_wifi_profile_wire import iface, method, prop, DEVICE, ACTIVE
from gi.repository import Gio, GLib
OLD=p.ROOT+"/Settings/1";NEW=p.ROOT+"/Settings/2";HIDDEN=p.ROOT+"/Settings/3";HIDDEN_ON=p.ROOT+"/Settings/4"
AP=[p.ROOT+"/AccessPoint/"+str(i) for i in range(1,5)]; NEW_ACTIVE=p.ROOT+"/ActiveConnection/2";HIDDEN_ACTIVE=p.ROOT+"/ActiveConnection/3"
SSID="Enterprise fixture"; HSSID="Hidden EAP"
DRAFT={"enabled":True,"method":"peap","identity":"fictional@example.test","password":"fictional-secret","confirmReplaceSecurity":True,"systemCaCerts":True,"domainSuffixMatch":"radius.example.test","domainMatch":"","phase2Auth":"mschapv2","phase2Eap":"","anonymousIdentity":""}
def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    old=profile();docs={OLD:old};active=[ACTIVE];mutations=[]
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="ListConnections":out=v("(ao)",(list(docs),))
            elif name=="GetDevices":out=v("(ao)",([DEVICE],))
            elif name=="GetAllAccessPoints":out=v("(ao)",(AP,))
            elif name=="GetSettings":out=GLib.Variant.new_tuple(p.encode(docs[path]))
            elif name in {"AddConnection2","AddAndActivateConnection2"}:
                data=p.groups(args.get_child_value(0));w=data["802-11-wireless"];e=data["802-1x"]
                assert p.value(e,"identity")==DRAFT["identity"] and p.value(e,"eap")==["peap"] and p.value(e,"domain-suffix-match")=="radius.example.test"
                assert e.pop("password").unpack()==DRAFT["password"] and p.value(data["802-11-wireless-security"],"key-mgmt")=="wpa-eap"
                assert p.value(data["connection"],"autoconnect") is False and ACTIVE in active
                hidden=p.value(w,"hidden");ssid=bytes(p.value(w,"ssid")).decode();assert (hidden and ssid in {HSSID,"Hidden EAP active"}) or (not hidden and ssid==SSID)
                if name=="AddAndActivateConnection2":
                    assert args.get_child_value(1).unpack()==DEVICE
                    if hidden:
                        assert args.get_child_value(2).unpack()=="/" and len(mutations)==2;docs[HIDDEN_ON]=data;active.append(HIDDEN_ACTIVE);out=v("(ooa{sv})",(HIDDEN_ON,HIDDEN_ACTIVE,{}))
                    else:
                        assert args.get_child_value(2).unpack()==AP[1] and not mutations;docs[NEW]=data;active.append(NEW_ACTIVE);out=v("(ooa{sv})",(NEW,NEW_ACTIVE,{}))
                else:
                    assert hidden and len(mutations)==1;docs[HIDDEN]=data;out=v("(oa{sv})",(HIDDEN,{}))
                mutations.append(name)
            else:raise AssertionError("unexpected mutation or secret read")
            inv.return_value(out)
        except AssertionError:inv.return_dbus_error(p.NM_NAME+".Error.Refused","fixture rejected")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",1)
        if name=="ActiveConnections":return v("ao",active)
        if name=="Connection":return v("o",OLD if path==ACTIVE else HIDDEN_ON if path==HIDDEN_ACTIVE else NEW)
        if name=="State":return v("u",2)
        if name in {"WirelessEnabled","WirelessHardwareEnabled","Managed"}:return v("b",True)
        if name=="DeviceType":return v("u",2)
        if name=="Interface":return v("s","fixture-wlan")
        if name=="ActiveConnection":return v("o",ACTIVE)
        if name=="PermHwAddress":return v("s","02:00:00:00:00:99")
        i=AP.index(path)
        if name=="Ssid":return v("ay",(SSID if i!=2 else "Other fixture").encode())
        if name=="HwAddress":return v("s",f"02:00:00:00:00:{i+1:02X}")
        if name=="Mode":return v("u",2)
        if name=="RsnFlags":return v("u",520 if i!=3 else 8192)
        if name=="WpaFlags":return v("u",0)
    root=p.NM_NAME
    objects=[(p.ROOT,iface(root,method("GetDevices",(),("ao",))+method("AddAndActivateConnection2",("a{sa{sv}}","o","o","a{sv}"),("o","o","a{sv}")),prop("ActiveConnections","ao")+prop("WirelessEnabled","b")+prop("WirelessHardwareEnabled","b"))),
      (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))+method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}")))),
      (DEVICE,iface(root+".Device",props=prop("DeviceType","u")+prop("Managed","b")+prop("Interface","s")+prop("ActiveConnection","o"))),
      (DEVICE,iface(root+".Device.Wireless",method("GetAllAccessPoints",(),("ao",)),prop("PermHwAddress","s")))]
    for path in [OLD,NEW,HIDDEN,HIDDEN_ON]:objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t"))))
    for path in [ACTIVE,NEW_ACTIVE,HIDDEN_ACTIVE]:objects.append((path,iface(root+".Connection.Active",props=prop("State","u")+prop("Connection","o"))))
    for path in AP:objects.append((path,iface(root+".AccessPoint",props=prop("Ssid","ay")+prop("HwAddress","s")+prop("Mode","u")+prop("RsnFlags","u")+prop("WpaFlags","u"))))
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()
def run():
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True); server=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0];address=daemon.stdout.readline().strip();assert address.startswith("unix:")
        with tempfile.TemporaryDirectory() as root:
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=address,XDG_DATA_HOME=root)
            server=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([server.stdout],[],[],5)[0] and server.stdout.readline().strip()=="READY"
            def cli(r):
                d=subprocess.run([sys.executable,"-B",p.__file__],input=json.dumps(r)+"\n",text=True,capture_output=True,check=True,timeout=30,env=env)
                assert DRAFT["password"] not in d.stdout+d.stderr
                return json.loads(d.stdout)
            req={"action":"prepare-enterprise","ssid":SSID,"deviceName":"fixture-wlan","security":"wpa2-eap"}
            offer=cli(req);assert offer["ok"] and [a["path"] for a in offer["accessPoints"]]==AP[:2] and offer["template"]["securityDetails"]["enterprise"]["editable"]
            connect=dict(req,action="connect-enterprise",owner=offer["owner"],device=DEVICE,ap=AP[1],bssid=offer["accessPoints"][1]["bssid"],enterprise=DRAFT)
            assert not cli(dict(connect,bssid="02:00:00:00:00:FF"))["ok"]
            assert not cli(dict(connect,owner=":1.999"))["ok"]
            assert not cli(dict(connect,enterprise=dict(DRAFT,systemCaCerts=False)))["ok"]
            assert not cli(dict(connect,security="wpa-eap"))["ok"]
            rec=cli(connect);assert rec["ok"] and rec["profile"]["active"] and rec["profile"]["securityDetails"]["enterprise"]["method"]=="peap",rec
            assert not cli(req)["ok"] and not cli(connect)["ok"]
            hidden={"action":"create-hidden","owner":offer["owner"],"device":"","ssid":HSSID,"security":"wpa-eap","password":"","enterprise":DRAFT,"connect":False}
            saved=cli(hidden);assert saved["ok"] and saved["profile"]["hidden"] and not saved["profile"]["active"],saved
            assert not cli(hidden)["ok"]
            activated=cli(dict(hidden,ssid="Hidden EAP active",device=DEVICE,connect=True));assert activated["ok"] and activated["profile"]["hidden"] and activated["profile"]["active"],activated
        print("NETWORK_ENTERPRISE_ONBOARDING_WIRE_PASS")
    finally:
        if server:server.terminate();server.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
