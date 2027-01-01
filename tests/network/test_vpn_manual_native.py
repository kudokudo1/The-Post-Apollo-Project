"""Actual installed Gtk/libnma VPN editor widgets + private NetworkManager bus."""
import os
from pathlib import Path
import select
import subprocess
import sys
import tempfile
from test_wifi_profiles import p,v
from test_wifi_profile_wire import iface,method,prop
from gi.repository import Gio,GLib,NM
import vpn_editor as editor

EXISTING=p.ROOT+"/Settings/1"
OLD_ID="01000000-0000-4000-8000-000000000001"
MODE_LIST=list(editor.inventory.MODES)
PATHS=[p.ROOT+"/Settings/"+str(i+2) for i in range(len(MODE_LIST))]
def seeded():
    c=editor.make_connection("vpn-gp")
    top=c.get_setting_connection();top.set_property("id","Fixture existing");top.set_property("uuid",OLD_ID)
    vpn=c.get_setting_vpn()
    for key,value in {"gateway":"old.example.invalid","future-provider-option":"preserve-me","cookie":"fictional-legacy-secret","cookie-flags":"2"}.items():vpn.add_data_item(key,value)
    vpn.add_secret("cookie","fictional-stored-secret")
    return p.groups(c.to_dbus(NM.ConnectionSerializationFlags.ALL))

def serve():
    bus=Gio.bus_get_sync(Gio.BusType.SYSTEM,None)
    bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus","RequestName",v("(su)",(p.NM_NAME,0)),GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,2000,None)
    docs={EXISTING:seeded()};versions={EXISTING:7};created=0;edits=0;sealed_secrets={}
    def call(conn,sender,path,interface,name,args,inv):
        nonlocal created,edits
        try:
            if name=="ListConnections":out=v("(ao)",(list(docs),))
            elif name=="GetSettings":
                # Deliberately return the fictional secret on existing record;
                # client must strip it before native editor and update.
                out=GLib.Variant.new_tuple(p.encode(docs[path]))
            elif name=="AddConnection2":
                assert args.get_child_value(1).unpack()==33
                data=p.groups(args.get_child_value(0));c=NM.SimpleConnection.new_from_dbus(p.encode(data))
                mode=editor.mode_of(c);assert mode in MODE_LIST and c.verify()
                top=c.get_setting_connection()
                assert not top.get_autoconnect() and top.get_connection_type()=="vpn" and len(p.value(data["connection"],"permissions"))==1
                assert top.get_uuid() not in [p.value(x["connection"],"uuid") for x in docs.values()]
                if mode=="vpn-openvpn":
                    cert=Path(c.get_setting_vpn().get_data_item("ca"))
                    assert cert.is_file() and cert.parent.name=="post-apollo-"+top.get_uuid() and cert.stat().st_mode&0o777==0o600
                # No secret readback.
                hidden=data["vpn"].pop("secrets",None)
                target=PATHS[created];sealed_secrets[target]=hidden;docs[target]=data;versions[target]=1;created+=1
                out=v("(oa{sv})",(target,{}))
            elif name=="Update2" and path!=EXISTING:
                assert path in docs and args.get_child_value(1).unpack()==97
                assert args.get_child_value(2).unpack()=={"version-id":versions[path]}
                before=docs[path];data=p.groups(args.get_child_value(0))
                original=NM.SimpleConnection.new_from_dbus(p.encode(before))
                next_profile=NM.SimpleConnection.new_from_dbus(p.encode(data))
                assert editor.mode_of(original)==editor.mode_of(next_profile)=="vpn-openvpn"
                assert original.get_setting_connection().get_uuid()==next_profile.get_setting_connection().get_uuid()
                assert "secrets" not in data["vpn"] or not p.value(data["vpn"],"secrets")
                old=Path(original.get_setting_vpn().get_data_item("ca"))
                new=Path(next_profile.get_setting_vpn().get_data_item("ca"))
                assert old.is_file() and new.is_file()
                if old!=new:
                    assert old.read_bytes()!=new.read_bytes()
                    assert new.parent.name.startswith("post-apollo-"+next_profile.get_setting_connection().get_uuid()+"-replacement-"+str(versions[path])+"-")
                    assert new.stat().st_mode&0o777==0o600
                else:
                    assert original.get_setting_connection().get_id()!=next_profile.get_setting_connection().get_id()
                assert sealed_secrets[path] is not None # original stored synthetic secret remains private
                docs[path]=data;versions[path]+=1
                if next_profile.get_setting_connection().get_id()=="Fixture unknown replacement":
                    inv.return_dbus_error("org.freedesktop.NetworkManager.TestUnknown","fixture lost post-dispatch reply")
                    return
                out=v("(a{sv})",({},))
            elif name=="Update2":
                assert path==EXISTING and edits==0 and args.get_child_value(1).unpack()==97
                assert args.get_child_value(2).unpack()=={"version-id":7}
                data=p.groups(args.get_child_value(0));vpn=p.value(data["vpn"],"data")
                assert "secrets" not in data["vpn"] or not p.value(data["vpn"],"secrets")
                assert vpn["gateway"]=="new.example.invalid" and vpn["future-provider-option"]=="preserve-me"
                assert vpn["cookie"]=="fictional-legacy-secret" and vpn["cookie-flags"]=="2"
                assert p.value(data["connection"],"uuid")==OLD_ID
                data["vpn"]["secrets"]=docs[path]["vpn"]["secrets"] # preserve NM secret
                docs[path]=data;versions[path]+=1;edits+=1
                out=v("(a{sv})",({},))
            else:raise AssertionError("no activation, GetSecrets or retry")
            inv.return_value(out)
        except Exception:
            inv.return_dbus_error("org.freedesktop.NetworkManager.TestRefused","private manual editor fixture refused")
    def properties(conn,sender,path,interface,name):
        if name=="VersionId":return v("t",versions.get(path,1))
        if name=="ActiveConnections":return v("ao",[])
    objects=[(p.ROOT,iface(p.NM_NAME,props=prop("ActiveConnections","ao"))),
        (p.ROOT+"/Settings",iface(p.SETTINGS,method("ListConnections",(),("ao",))+method("AddConnection2",("a{sa{sv}}","u","a{sv}"),("o","a{sv}"))))]
    for path in [EXISTING]+PATHS:
        objects.append((path,iface(p.CONNECTION,method("GetSettings",(),("a{sa{sv}}",))+method("Update2",("a{sa{sv}}","u","a{sv}"),("a{sv}",)),prop("VersionId","t"))))
    for path,info in objects:bus.register_object(path,info,call,properties,None)
    print("READY",flush=True);GLib.MainLoop().run()

def fill(Gtk,mode,widget,certificate,gateway="vpn.example.invalid"):
    def put(key,text):
        w=editor.by_id(Gtk,widget,key);assert w is not None,key;w.set_text(text)
    put("gateway_entry",gateway)
    family,_=editor.inventory.MODES[mode]
    if family=="openvpn":
        editor.by_id(Gtk,widget,"auth_combo").set_active(1)
        put("pw_username_entry","fixture")
        chooser=editor.by_id(Gtk,widget,"pw_ca_cert")
        chooser.set_cert(str(certificate),NM.Setting8021xCKScheme.PATH)
    elif family=="ssh":
        for key,text in [("remote_ip_entry","10.0.0.1"),("local_ip_entry","10.0.0.2"),("netmask_entry","255.255.255.0")]:put(key,text)
    elif family=="vpnc":
        put("group_entry","fixture");put("user_entry","fixture")

def run():
    Gtk=editor.gtk_init()
    native=p.Native()
    with tempfile.TemporaryDirectory() as d:
        cert=Path(d)/"ca.pem";key=Path(d)/"key.pem"
        subprocess.run(["openssl","req","-x509","-newkey","rsa:2048","-days","1","-nodes","-subj","/CN=fixture.invalid","-keyout",str(key),"-out",str(cert)],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        for mode in MODE_LIST:
            c=editor.make_connection(mode)
            plugin,host,widget=editor.plugin_editor(Gtk,mode,c)
            fill(Gtk,mode,widget,cert)
            candidate=editor.clone(c);assert host.update_connection(candidate)
            candidate,materials=editor.prepare_create(mode,candidate,"Fixture "+mode)
            assert editor.mode_of(candidate)==mode
            assert editor.importer.save_with_material(candidate,materials,native)=="SAVED_INACTIVE"
        receipt={"id":OLD_ID,"owner":native.owner,"path":EXISTING,"version":"7"}
        original,_=editor.exact_row(native,"vpn-gp",receipt)
        projected=editor.editor_projection(original)
        assert "cookie" not in editor.vpn_data(projected) and not editor.vpn_secrets(projected)
        plugin,host,widget=editor.plugin_editor(Gtk,"vpn-gp",projected)
        baseline=editor.freeze_for_edit(host,projected)
        fill(Gtk,"vpn-gp",widget,cert,"new.example.invalid")
        updated=editor.clone(projected);assert host.update_connection(updated)
        result=editor.patch_existing(original,baseline,updated,"Fixture renamed","vpn-gp")
        assert editor.vpn_data(result)["future-provider-option"]=="preserve-me"
        assert editor.save_existing(native,receipt,"vpn-gp",original,result)=="SAVED_EXISTING"
        try:editor.exact_row(native,"vpn-gp",receipt)
        except editor.Refused:pass
        else:raise AssertionError("stale receipt admitted")
        updated.get_setting_vpn().add_secret("cookie","fictional-new")
        try:editor.patch_existing(original,baseline,updated,"Fixture renamed","vpn-gp")
        except editor.Refused:pass
        else:raise AssertionError("partial replacement admitted")
    print("NETWORK_VPN_MANUAL_NATIVE_PASS")

if __name__=="__main__":serve() if "--serve" in sys.argv else run()
