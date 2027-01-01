#!/usr/bin/python3
"""Hosted installed libnm VPN editor, exact inactive create/update, no GetSecrets."""
import json
import os
import pwd
import re
import sys
import uuid
from pathlib import Path
import gi
gi.require_version("NM","1.0")
from gi.repository import NM,GLib

import vpn_inventory as inventory
import vpn_import as importer
import vpn_import_material as material
import wifi_profiles as profiles

# Secret-like legacy VPN data must not be displayed by the plugin editor or
# modified by a non-secret edit. The actual unknown data stays in original.
SECRET_DATA=re.compile(r"(?:^|[-_ ])(?:password|passwd|secret|cookie|pin|token|string|psk|passphrase)(?:$|[-_ ])",re.I)
FLAGS=re.compile(r"(?:^|[-_ ])flags$",re.I)
SCRIPT=re.compile(r"(?:^|[-_ ])(?:script|wrapper|exec)(?:$|[-_ ])",re.I)
RECEIPT_PATH=re.compile(r"/org/freedesktop/NetworkManager/Settings/[0-9]+\Z")
OWNER=re.compile(r":[0-9]+\.[0-9]+\Z")
class Refused(Exception):pass
def require(ok,code):
    if not ok:raise Refused(code)

def load_plugin(mode):
    require(mode in inventory.MODES,"EDITOR_UNAVAILABLE")
    caps=inventory.capabilities(mode)
    require(caps["installed"] and caps["protocolAvailable"] and caps["editorPresent"],"EDITOR_UNAVAILABLE")
    family,proto=inventory.MODES[mode]
    # Same trusted fixed metadata and native load as saved-config import.
    path=Path("/usr/lib/NetworkManager/VPN")/("nm-"+family+"-service.name")
    info=NM.VpnPluginInfo.new_from_file(str(path))
    require(info.get_service()==inventory.PREFIX+family,"EDITOR_UNAVAILABLE")
    return info.load_editor_plugin()

def make_connection(mode):
    family,proto=inventory.MODES[mode]
    connection=NM.SimpleConnection.new()
    top=NM.SettingConnection.new()
    top.set_property("id","VPN")
    top.set_property("uuid",str(uuid.uuid4()))
    top.set_property("type","vpn")
    top.set_property("autoconnect",False)
    top.add_permission("user",pwd.getpwuid(os.getuid()).pw_name,None)
    connection.add_setting(top)
    vpn=NM.SettingVpn.new()
    vpn.set_property("service-type",inventory.PREFIX+family)
    if proto:vpn.add_data_item("protocol",proto)
    connection.add_setting(vpn)
    connection.normalize()
    return connection

def clone(connection):
    return NM.SimpleConnection.new_from_dbus(connection.to_dbus(NM.ConnectionSerializationFlags.ALL))
def vpn_data(connection):
    setting=connection.get_setting_vpn()
    return {k:setting.get_data_item(k) for k in setting.get_data_keys() or []}
def vpn_secrets(connection):
    setting=connection.get_setting_vpn()
    return {k:setting.get_secret(k) for k in setting.get_secret_keys() or []}
def mode_of(connection):
    return inventory.mode_for(connection.get_setting_vpn().get_service_type(),vpn_data(connection))
def safe_name(name):
    require(type(name) is str and bool(name.strip()) and len(name)<=128 and profiles.label(name)==name,"INVALID_NAME")
    return name

def ensure_mode(connection,mode):
    require(connection.get_setting_vpn() is not None and mode_of(connection)==mode,"MODE_CHANGED")
    family,proto=inventory.MODES[mode]
    if proto:connection.get_setting_vpn().add_data_item("protocol",proto)
    require(connection.verify(),"INVALID_CONFIGURATION")

def material_for_create(connection,mode):
    family,_=inventory.MODES[mode]
    if family!="openvpn":return {}
    # These are paths the user just deliberately chose in the actual native
    # certificate/key controls. Same exact bounded local reader as Import.
    refs=material.refs(connection,family)
    seen={};result={}
    for key,path in refs.items():
        if path not in seen:seen[path]=importer.read_selected(path)[0]
        result[key]=material.check_material(key,seen[path])
    return result

def prepare_create(mode,edited,name):
    c=clone(edited)
    top=c.get_setting_connection()
    top.set_property("id",safe_name(name))
    require(top.get_connection_type()=="vpn" and not top.get_autoconnect(),"INVALID_CONFIGURATION")
    require(set(c.to_dbus(NM.ConnectionSerializationFlags.ALL).unpack())<={"connection","vpn","ipv4","ipv6","proxy"},"INVALID_CONFIGURATION")
    ensure_mode(c,mode)
    data=vpn_data(c)
    require(not any(value and SCRIPT.search(key) for key,value in data.items()) and data.get("enable_csd_trojan","no")!="yes","UNSUPPORTED_SCRIPT")
    return c,material_for_create(c,mode)

def exact_row(native,mode,receipt):
    require(type(receipt) is dict and set(receipt)=={"id","path","owner","version"}
        and type(receipt["id"]) is str and profiles.UUID.fullmatch(receipt["id"])
        and type(receipt["path"]) is str and RECEIPT_PATH.fullmatch(receipt["path"])
        and type(receipt["owner"]) is str and OWNER.fullmatch(receipt["owner"])
        and type(receipt["version"]) is str and receipt["version"].isdigit(),"STALE_PROFILE")
    active=native.active_paths()
    require(native.owner==receipt["owner"] and receipt["path"] in native.paths() and receipt["path"] not in active,"STALE_PROFILE")
    settings,version=native.read(receipt["path"],active)
    top=settings.get("connection",{})
    require(profiles.value(top,"uuid")==receipt["id"] and str(version)==receipt["version"] and profiles.value(top,"type")=="vpn","STALE_PROFILE")
    require(not profiles.marker(settings) and receipt["id"] not in profiles.trash_rows(native),"STALE_PROFILE")
    # Remove even a mistakenly returned secret from every NM setting before
    # showing the native plugin. No GetSecrets is ever asked.
    clean=profiles.nonsecret(settings)
    original=NM.SimpleConnection.new_from_dbus(profiles.encode(clean))
    require(mode_of(original)==mode,"STALE_PROFILE")
    return original,version

def editor_projection(original):
    safe=clone(original)
    vpn=safe.get_setting_vpn()
    for key,value in vpn_data(safe).items():
        if SECRET_DATA.search(key) and not FLAGS.search(key):
            vpn.remove_data_item(key)
    return safe

def patch_existing(original,baseline,edited,name,mode,material_changes=frozenset()):
    """Apply only native widget's changed nonsecret options. Preserve all
    unknown stored data, secret flags, other settings and original identity.
    Replacement stored secret edits require a separate custody transaction."""
    require(mode_of(edited)==mode,"MODE_CHANGED")
    require(not any(vpn_secrets(edited).values()),"SECRET_REPLACEMENT_REFUSED")
    before=vpn_data(baseline);after=vpn_data(edited)
    changed={k for k in set(before)|set(after) if before.get(k)!=after.get(k)}
    require(not any(SECRET_DATA.search(k) or FLAGS.search(k) for k in changed),"SECRET_REPLACEMENT_REFUSED")
    require(not any(SCRIPT.search(k) for k in changed) and not ("enable_csd_trojan" in changed and after.get("enable_csd_trojan")=="yes"),"UNSUPPORTED_SCRIPT")
    # Existing certificate/material changes need a distinct reviewed custody
    # replacement, rather than rewriting the old durable path in place.
    if inventory.MODES[mode][0]=="openvpn":
        require(set(material_changes)<=material.MATERIAL_KEYS and changed.intersection(material.MATERIAL_KEYS)<=set(material_changes),"MATERIAL_REPLACEMENT_REFUSED")
    result=clone(original)
    target=result.get_setting_vpn()
    for key in changed:
        if key in after:target.add_data_item(key,after[key])
        else:target.remove_data_item(key)
    # Native plugin's optional user-name setting, data and only data group.
    baseline_user=baseline.get_setting_vpn().get_user_name()
    new_user=edited.get_setting_vpn().get_user_name()
    if baseline_user!=new_user:target.set_property("user-name",new_user)
    result.get_setting_connection().set_property("id",safe_name(name))
    require(mode_of(result)==mode and result.verify(),"INVALID_CONFIGURATION")
    return result

def save_existing(native,receipt,mode,original,result,before_dispatch=lambda:None,on_verified=lambda version:None):
    observed,version=exact_row(native,mode,receipt)
    require(observed.compare(original,NM.SettingCompareFlags.IGNORE_SECRETS),"STALE_PROFILE")
    # Existing canonical exact CAS + disk + block auto-connect + no reapply.
    # No incoming secrets, so NetworkManager preserves its stored secrets.
    outgoing=result.to_dbus(NM.ConnectionSerializationFlags.WITH_NON_SECRET)
    before_dispatch()
    native.update_enterprise(receipt["path"],version,outgoing)
    current,new_version=native.read(receipt["path"],native.active_paths())
    actual=NM.SimpleConnection.new_from_dbus(profiles.encode(profiles.nonsecret(current)))
    require(new_version>version and actual.compare(result,NM.SettingCompareFlags.IGNORE_SECRETS)
        and receipt["path"] not in native.active_paths(),"OUTCOME_UNKNOWN")
    on_verified(new_version)
    return "SAVED_EXISTING"

def capture_existing_materials(candidate,changed):
    """Only explicitly selected, changed paths, never read the old set."""
    require(mode_of(candidate)=="vpn-openvpn","MODE_CHANGED")
    refs=material.refs(candidate,"openvpn")
    selected={key:refs[key] for key in changed if key in refs}
    seen={};captured={}
    for key,path in selected.items():
        if path not in seen:seen[path]=importer.read_selected(path)[0]
        captured[key]=material.check_material(key,seen[path])
    return captured,selected

def save_existing_material(native,receipt,mode,original,result,materials,refs):
    if not materials:
        return save_existing(native,receipt,mode,original,result)
    require(mode=="vpn-openvpn" and set(materials)==set(refs) and set(refs)<=material.MATERIAL_KEYS,
            "MATERIAL_REPLACEMENT_REFUSED")
    observed,version=exact_row(native,mode,receipt)
    require(observed.compare(original,NM.SettingCompareFlags.IGNORE_SECRETS),"STALE_PROFILE")
    require(all(vpn_data(result).get(key)==path for key,path in refs.items()),"MATERIAL_REPLACEMENT_REFUSED")
    custody=material.Custody(receipt["id"],materials,refs,replacement_version=version)
    try:
        paths=custody.install()
        revised=clone(result);vpn=revised.get_setting_vpn()
        for key,path in paths.items():vpn.add_data_item(key,path)
        require(revised.verify() and mode_of(revised)==mode,"INVALID_CONFIGURATION")
        # The existing exact-version inactive Update2 owns the dispatch. A
        # stale preflight abort removes only the new generation; once the
        # request can be sent, retain the generation on unknown outcome.
        return save_existing(native,receipt,mode,original,revised,custody.before_dispatch,custody.complete)
    finally:custody.abort()

def gtk_init():
    from enterprise_file_picker import prefer_native_wayland
    prefer_native_wayland()
    gi.require_version("Gtk","3.0");gi.require_version("NMA","1.0")
    from gi.repository import Gtk,NMA,GObject
    require(Gtk.init_check([])[0],"EDITOR_UNAVAILABLE")
    # libnma's actual custom certificate widget must be registered before
    # loading installed GtkBuilder resources of OpenConnect/VPNC.
    GObject.type_ensure(NMA.CertChooser.__gtype__)
    return Gtk

def widgets(root):
    yield root
    if hasattr(root,"get_children"):
        for child in root.get_children():yield from widgets(child)

def by_id(Gtk,root,name):
    return next((w for w in widgets(root) if Gtk.Buildable.get_name(w)==name),None)

def plugin_editor(Gtk,mode,connection):
    plugin=load_plugin(mode)
    editor=plugin.get_editor(connection)
    widget=editor.get_widget()
    require(isinstance(widget,Gtk.Widget),"EDITOR_UNAVAILABLE")
    if inventory.MODES[mode][0]=="openconnect":
        selector=by_id(Gtk,widget,"protocol_combo")
        if selector:selector.set_sensitive(False)
    return plugin,editor,widget

def freeze_for_edit(editor,projection):
    baseline=clone(projection)
    require(editor.update_connection(baseline),"INVALID_CONFIGURATION")
    return baseline

def run(mode,receipt,on_ready=lambda:None):
    Gtk=gtk_init()
    native=profiles.Native()
    if receipt is not None:
        original,_=exact_row(native,mode,receipt)
        projection=editor_projection(original)
    else:
        original=None;projection=make_connection(mode)
    plugin,editor,widget=plugin_editor(Gtk,mode,projection)
    baseline=freeze_for_edit(editor,projection) if original else None
    dialog=Gtk.Dialog(title=("Edit saved" if original else "Add")+" VPN configuration")
    dialog.set_default_size(560,650)
    dialog.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Review",Gtk.ResponseType.OK)
    box=dialog.get_content_area();box.set_spacing(8);box.set_border_width(12)
    title=Gtk.Label(label=mode.removeprefix("vpn-").upper()+" // INSTALLED NETWORKMANAGER PROVIDER")
    title.set_xalign(0);box.pack_start(title,False,False,0)
    name=Gtk.Entry();name.set_max_length(128);name.set_text(projection.get_setting_connection().get_id() if original else "")
    name.set_placeholder_text("Connection name");box.pack_start(name,False,False,0)
    if original:
        label=Gtk.Label(label="Existing credentials are not loaded. Secret and OpenVPN material replacements are disabled; nonsecret changes apply next connection.")
        label.set_line_wrap(True);label.set_xalign(0);box.pack_start(label,False,False,0)
    view=Gtk.ScrolledWindow();view.set_policy(Gtk.PolicyType.NEVER,Gtk.PolicyType.AUTOMATIC);view.add(widget)
    box.pack_start(view,True,True,0)
    notice=Gtk.Label();notice.set_line_wrap(True);notice.set_xalign(0);box.pack_start(notice,False,False,0)
    # A map event, not process start, is the actual GTK presentation receipt.
    # Keep a normal Gtk toplevel so provider Advanced/file dialogs work.
    mapped=False
    def on_map(*_):
        nonlocal mapped
        if not mapped:
            mapped=True
            on_ready()
        return False
    dialog.connect("map-event",on_map)
    dialog.set_role("post-apollo-network-vpn-editor")
    dialog.show_all()
    dialog.present()
    # Network keeps its launch/status surface until this receipt, then yields
    # its layer to the real normal provider window without hiding its frame.
    try:
        while dialog.run()==Gtk.ResponseType.OK:
            try:
                edited=clone(projection)
                require(editor.update_connection(edited),"INVALID_CONFIGURATION")
                if original:
                    candidate=patch_existing(original,baseline,edited,name.get_text(),mode);materials={}
                else:candidate,materials=prepare_create(mode,edited,name.get_text())
            except (Refused,GLib.Error,OSError,ValueError,TypeError,KeyError,material.MaterialError,importer.Refused):
                notice.set_text("Configuration not admitted. Check required provider fields; existing secrets/material and executable wrappers cannot be replaced here.")
                continue
            review=Gtk.MessageDialog(transient_for=dialog,modal=True,message_type=Gtk.MessageType.QUESTION,buttons=Gtk.ButtonsType.NONE,text="Save VPN configuration?")
            review.format_secondary_text("Profile: "+candidate.get_setting_connection().get_id()+"\nProvider: "+mode.removeprefix("vpn-").upper()+
                ("\nChanges apply on a later connection. Existing stored secrets are preserved." if original else "\nNew inactive profile. Automatic connection disabled.")+
                ("\n"+str(len(materials))+" OpenVPN material item(s) will be copied into private profile storage." if materials else "")+
                "\nNo connection will be activated.")
            review.add_buttons("_Back",Gtk.ResponseType.CANCEL,"_Save",Gtk.ResponseType.OK)
            try:approved=review.run()==Gtk.ResponseType.OK
            finally:review.destroy()
            if not approved:continue
            try:
                return save_existing(native,receipt,mode,original,candidate) if original else importer.save_with_material(candidate,materials,native)
            except Refused as e:
                return str(e)
            except Exception:
                return "OUTCOME_UNKNOWN"
        return "CANCELLED"
    finally:dialog.destroy()

def main():
    # Native plugin diagnostics may include user-selected paths or values.
    # Preserve only a dedicated fixed-status output channel.
    status_fd=os.dup(1)
    with open(os.devnull,"wb") as sink:
        os.dup2(sink.fileno(),1);os.dup2(sink.fileno(),2)
    with os.fdopen(status_fd,"w") as out:
        def publish(code):
            out.write(json.dumps({"code":code})+"\n")
            out.flush()
        try:
            require(len(sys.argv)==3 and sys.argv[1] in inventory.MODES,"EDITOR_UNAVAILABLE")
            receipt=json.loads(sys.argv[2])
            result=run(sys.argv[1],receipt,lambda:publish("EDITOR_READY"))
        except Refused as e:result=str(e)
        except Exception:result="EDITOR_UNAVAILABLE"
        # Only the fixed readiness/terminal status; no native data or secrets.
        publish(result)
    return 0
if __name__=="__main__":raise SystemExit(main())
