"""Installed plugin and genuine private NetworkManager D-Bus import witness."""
import os
import select
import subprocess
import sys
import tempfile
from pathlib import Path
from test_wifi_profiles import p, v
from test_wifi_profile_wire import iface, method, prop
from gi.repository import Gio, GLib, NM
import vpn_import as importer

PATH=p.ROOT+"/Settings/99"
PCF=b"[main]\nDescription=Fixture\nHost=vpn.example.invalid\nGroupName=fictional\nUsername=fixture\nGroupPwd=fictional-only\n"
OPENCONNECT=b"[openconnect]\nDescription=Fixture\nHost=vpn.example.invalid\nProtocol=anyconnect\n"

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    stored={}
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="AddConnection2":
                assert not stored and args.get_child_value(1).unpack()==33
                data=p.groups(args.get_child_value(0))
                assert p.value(data["connection"],"type")=="vpn"
                assert p.value(data["connection"],"autoconnect") is False
                assert len(p.value(data["connection"],"permissions"))==1
                assert p.value(data["vpn"],"service-type")==importer.PREFIX+"vpnc"
                assert p.value(data["vpn"],"secrets",{}).get("IPSec secret")=="fictional-only"
                assert NM.SimpleConnection.new_from_dbus(p.encode(data)).verify()
                # GetSettings intentionally never reveals stored secrets.
                data["vpn"].pop("secrets",None);stored.update(data)
                out=v("(oa{sv})",(PATH,{}))
            elif name=="GetSettings" and stored:
                out=GLib.Variant.new_tuple(p.encode(stored))
            else:
                raise AssertionError("no activation, GetSecrets or retry admitted")
            inv.return_value(out)
        except Exception:
            inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","private VPN import refused")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",1)
        if name=="ActiveConnections":return v("ao",[])
    for path,info in [(p.ROOT,iface(p.NM_NAME,props=prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}")))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t")))]:
        bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def run():
    assert importer.trusted_plugin("vpnc")
    assert importer.trusted_plugin("openconnect")
    candidate=importer.parse("vpnc",PCF,"Fixture.pcf")
    assert candidate.verify() and not candidate.get_setting_connection().get_autoconnect()
    assert importer.parse("openconnect",OPENCONNECT,"Fixture.conf").get_setting_vpn().get_service_type()==importer.PREFIX+"openconnect"
    try:importer.parse("openvpn",b"client\ndev tun\nproto udp\nremote vpn.example.invalid 1194\nca /home/nonexistent/private.pem\nauth-user-pass\n","Fixture.ovpn")
    except importer.Refused as e:assert str(e)=="EXTERNAL_MATERIAL"
    else:raise AssertionError("external references must not become saved configs")
    try:importer.parse("vpnc",b"not a VPN","Fixture.pcf")
    except importer.Refused:pass
    else:raise AssertionError("wrong content admitted")
    with tempfile.TemporaryDirectory() as d:
        cfg=Path(d)/"Fixture.pcf";cfg.write_bytes(PCF)
        assert importer.read_selected(str(cfg))==(PCF,"Fixture.pcf")
        lnk=Path(d)/"link.pcf";lnk.symlink_to(cfg)
        try:importer.read_selected(str(lnk))
        except (OSError,ValueError,importer.Refused):pass
        else:raise AssertionError("symlink admitted")
        daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
        try:
            assert select.select([daemon.stdout],[],[],5)[0]
            env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=daemon.stdout.readline().strip(),XDG_DATA_HOME=d)
            service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
            assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
            script="import sys;sys.path.insert(0,'scripts/network');import vpn_import as i;from wifi_profiles import Native; c=i.parse('vpnc',sys.stdin.buffer.read(),'Fixture.pcf');print(i.save(c,Native()))"
            result=subprocess.run([sys.executable,"-B","-c",script],input=PCF,capture_output=True,env=env,timeout=25)
            assert result.returncode==0,result.stderr.decode()
            assert result.stdout==b"SAVED_INACTIVE\n" and b"fictional-only" not in result.stderr
        finally:
            if service:service.terminate();service.wait(timeout=5)
            daemon.terminate();daemon.wait(timeout=5)
    print("NETWORK_VPN_IMPORT_NATIVE_PASS")

if __name__=="__main__":serve() if "--serve" in sys.argv else run()
