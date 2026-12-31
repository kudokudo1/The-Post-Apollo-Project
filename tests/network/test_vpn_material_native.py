"""Inherited native plugins plus disposable OpenVPN certificate storage and private D-Bus."""
import json
import os
from pathlib import Path
import select
import stat
import subprocess
import sys
import tempfile
from test_wifi_profiles import p,v
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
import vpn_import as importer
from vpn_import_material import Custody, MaterialError

PATH=p.ROOT+"/Settings/99"
TLS_HEAD=b"client\ndev tun\nproto udp\nremote vpn.example.invalid 1194\nremote-cert-tls server\n"
SSH=b"#!/bin/bash\nAUTH_TYPE=ssh-agent\nREMOTE=vpn.example.invalid\nREMOTE_USERNAME=fictional\nREMOTE_IP=10.0.0.1\nLOCAL_IP=10.0.0.2\nNETMASK=255.255.255.0\nPORT=22\nMTU=1500\nREMOTE_DEV=0\nDEV_TYPE=tun\nTUNNEL_TYPE=point-to-point\n"

def fixture(root):
    root=Path(root)
    subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-days","1","-nodes","-subj","/CN=fixture.invalid","-keyout",str(root/"key.pem"),"-out",str(root/"ca.pem")],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
    key=(root/"key.pem").read_bytes();cert=(root/"ca.pem").read_bytes()
    data=TLS_HEAD+b"<ca>\n"+cert+b"</ca>\n<cert>\n"+cert+b"</cert>\n<key>\n"+key+b"</key>\n"
    (root/"Fixture.ovpn").write_bytes(data)
    return data,{"ca":cert,"cert":cert,"key":key}

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    stored={};root=Path(os.environ["XDG_DATA_HOME"])
    expected=Path(os.environ["FIXTURE_SOURCE"])
    def call(conn,sender,path,interface,name,args,inv):
        try:
            if name=="AddConnection2":
                assert not stored and args.get_child_value(1).unpack()==33
                data=p.groups(args.get_child_value(0))
                assert p.value(data["connection"],"autoconnect") is False
                assert len(p.value(data["connection"],"permissions"))==1
                kind=os.environ.get("FIXTURE_PROVIDER","openvpn")
                assert p.value(data["vpn"],"service-type")==importer.PREFIX+kind
                if kind=="openvpn":
                    profile=p.value(data["connection"],"uuid")
                    owned=root/"networkmanagement/certificates/nm-openvpn"/("post-apollo-"+profile)
                    fields=p.value(data["vpn"],"data")
                    for key in ("ca","cert","key"):
                        file=Path(fields[key])
                        assert file.parent==owned and stat.S_IMODE(file.stat().st_mode)==0o600
                        original=expected/("key.pem" if key=="key" else "ca.pem")
                        assert file.read_bytes()==original.read_bytes()
                    assert stat.S_IMODE(owned.stat().st_mode)==0o700
                    assert json.loads((owned/"receipt.json").read_text())["phase"]=="dispatching"
                assert NM.SimpleConnection.new_from_dbus(p.encode(data)).verify()
                data["vpn"].pop("secrets",None);stored.update(data)
                if "FIXTURE_UNKNOWN" in os.environ:
                    inv.return_dbus_error("org.freedesktop.NetworkManager.TestUnknown","original operation test")
                    return
                out=v("(oa{sv})",(PATH,{}))
            elif name=="GetSettings" and stored:
                out=GLib.Variant.new_tuple(p.encode(stored))
            else:
                raise AssertionError("no activation, secret retrieval or retry")
            inv.return_value(out)
        except Exception:
            inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","private material witness refused")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",1)
        if name=="ActiveConnections":return v("ao",[])
    for path,info in [(p.ROOT,iface(p.NM_NAME,props=prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}")))),
        (PATH,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",)),prop("VersionId","t")))]:
        bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def wire(root,blob,source,unknown,kind="openvpn",external=False):
    root.mkdir()
    daemon=subprocess.Popen(["dbus-daemon","--session","--nofork","--print-address=1"],stdout=subprocess.PIPE,text=True);service=None
    try:
        assert select.select([daemon.stdout],[],[],5)[0]
        env=dict(os.environ,DBUS_SYSTEM_BUS_ADDRESS=daemon.stdout.readline().strip(),XDG_DATA_HOME=str(root),
            XDG_CONFIG_HOME=str(root),XDG_CACHE_HOME=str(root),HOME=str(root),FIXTURE_SOURCE=str(source),FIXTURE_PROVIDER=kind, FIXTURE_EXTERNAL=str(int(external)))
        if unknown:env["FIXTURE_UNKNOWN"]="1"
        service=subprocess.Popen([sys.executable,"-B",__file__,"--serve"],stdout=subprocess.PIPE,text=True,env=env)
        assert select.select([service.stdout],[],[],5)[0] and service.stdout.readline().strip()=="READY"
        script="""import sys
sys.path.insert(0,'scripts/network');import vpn_import as i
from wifi_profiles import Native
import os
from pathlib import Path
kind=os.environ['FIXTURE_PROVIDER'];c,m,r=i.prepare(kind,sys.stdin.buffer.read(),'Fixture.ovpn' if kind=='openvpn' else 'Fixture.sh')
if os.environ['FIXTURE_EXTERNAL']=='1':
    for key in r:m[key]=i.read_selected(str(Path(os.environ['FIXTURE_SOURCE'])/('key.pem' if key=='key' else 'ca.pem')))[0]
else:assert not r
try: print(i.save_with_material(c,m,Native()))
except i.GLib.Error: print('OUTCOME_UNKNOWN')
"""
        result=subprocess.run([sys.executable,"-B","-c",script],input=blob,capture_output=True,env=env,timeout=30)
        assert result.returncode==0,result.stderr.decode()
        assert result.stdout==(b"OUTCOME_UNKNOWN\n" if unknown else b"SAVED_INACTIVE\n")
        assert b"PRIVATE KEY" not in result.stdout+result.stderr
        dirs=list((root/"networkmanagement/certificates/nm-openvpn").glob("post-apollo-*"))
        if kind=="ssh":
            assert not dirs
            return
        assert len(dirs)==1
        receipt=json.loads((dirs[0]/"receipt.json").read_text())
        assert receipt["phase"]==("dispatching" if unknown else "saved") and len(receipt["files"])==3
        assert all((dirs[0]/name).is_file() for name in receipt["files"])
    finally:
        if service:service.terminate();service.wait(timeout=5)
        daemon.terminate();daemon.wait(timeout=5)

def run():
    with tempfile.TemporaryDirectory() as tmp:
        root=Path(tmp);source=root/"source";source.mkdir()
        blob,expected=fixture(source)
        c,m,r=importer.prepare("openvpn",blob,"Fixture.ovpn")
        assert not r and set(m)==set(expected) and all(m[k].strip()==expected[k].strip() for k in m)
        # Native imported data retains material reference, but does not touch
        # selected config's parent, nor create any host custody on preview.
        assert not (root/"networkmanagement").exists()
        c2,m2,r2=importer.prepare("openvpn",TLS_HEAD+b"ca /home/fictional/no-read.pem\nauth-user-pass\n","External.ovpn")
        assert not m2 and list(r2)==["ca"]
        assert importer.read_selected(str(source/"ca.pem"))[0]==expected["ca"]
        assert importer.prepare("ssh",SSH,"Fixture.sh")[0].get_setting_vpn().get_service_type()==importer.PREFIX+"ssh"
        # No Save: no durable material. Pre-dispatch cancellation/failure
        # removes only its own prepared directory. A collision is refused.
        dry=root/"dry";dry.mkdir();identity=c.get_setting_connection().get_uuid()
        refs=importer.material.refs(c,"openvpn")
        custody=Custody(identity,m,refs,dry)
        paths=custody.install();assert all(Path(x).is_file() for x in paths.values())
        collision=Custody(identity,m,refs,dry)
        try:collision.install()
        except MaterialError:pass
        else:raise AssertionError("must not overwrite owned UUID")
        assert all(Path(x).is_file() for x in paths.values())
        custody.abort();assert not custody.directory.exists()
        wire(root/"saved",blob,source,False)
        wire(root/"unknown",blob,source,True)
        external=TLS_HEAD+b"ca /unread/ca.pem\ncert /unread/cert.pem\nkey /unread/key.pem\n"
        wire(root/"external",external,source,False,external=True)
        wire(root/"ssh",SSH,source,False,kind="ssh")
        # Native importer must never read a referenced proxy auth file.
        try:importer.prepare("openvpn",TLS_HEAD+b"ca /unread/ca.pem\nhttp-proxy proxy.invalid 8080 /usr/share/unknown\nauth-user-pass\n","Blocked.ovpn")
        except importer.Refused as e:assert str(e)=="EXTERNAL_MATERIAL"
        else:raise AssertionError("unselected proxy auth file accepted")
        # Actual native PKCS#12 aliases retain exactly one durable file.
        import base64
        bundle=source/"bundle.p12"
        subprocess.run(["openssl","pkcs12","-export","-inkey",str(source/"key.pem"),"-in",str(source/"ca.pem"),"-out",str(bundle),"-passout","pass:"],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,check=True)
        c3,m3,r3=importer.prepare("openvpn",TLS_HEAD+b"<pkcs12>\n"+base64.encodebytes(bundle.read_bytes())+b"</pkcs12>\n","Bundle.ovpn")
        assert not r3 and set(m3)=={"ca","cert","key"}
        p12=Custody(c3.get_setting_connection().get_uuid(),m3,importer.material.refs(c3,"openvpn"),dry)
        paths=p12.install();assert len(set(paths.values()))==1 and Path(paths["key"]).read_bytes()==bundle.read_bytes()
        p12.abort()
    print("NETWORK_VPN_MATERIAL_NATIVE_PASS")
if __name__=="__main__":serve() if "--serve" in sys.argv else run()
