#!/usr/bin/python3
"""Explicit installed-plugin VPN import. The only external reply is a status code."""
import json
import os
import pwd
from pathlib import Path
import re
import stat
import shlex
import subprocess
import sys
import uuid
from contextlib import ExitStack
import vpn_import_material as material

import gi
gi.require_version("NM", "1.0")
from gi.repository import GLib, NM

PLUGINS = {"openconnect":"OpenConnect", "openvpn":"OpenVPN", "ssh":"SSH", "vpnc":"Cisco VPNC"}
PREFIX = "org.freedesktop.NetworkManager."
LIMIT = 2 * 1024 * 1024
SAFE_NAME = re.compile(r"[A-Za-z0-9_. -]{1,120}\Z")
FILE_KEYS = re.compile(r"(?:^|[-_ ])(?:ca|cert|certificate|key|file|path|script|config|identity|pkcs12|crl)(?:$|[-_ ])", re.I)
# These are known scalar options, not paths. Deliberately don't accept
# ambiguously named file/material references from provider output.
SCALARS = {"connection-type", "key-direction", "static-key-direction", "keysize", "key-size", "key-length",
           "cert-pass-flags", "password-flags", "secret-flags", "tls-auth-direction",
           "remote-cert-tls", "verify-x509-name", "remote-cert-eku", "remote-cert-ku",
           "ta-dir", "psk-flags", "group-password-flags", "user-password-flags"}

class Refused(Exception):
    pass

def trusted_plugin(kind):
    if kind not in PLUGINS:
        raise Refused("PLUGIN_UNAVAILABLE")
    path = Path("/usr/lib/NetworkManager/VPN") / ("nm-" + kind + "-service.name")
    metadata = path.stat(follow_symlinks=False)
    if not stat.S_ISREG(metadata.st_mode) or metadata.st_uid != 0 or metadata.st_mode & 0o022:
        raise Refused("PLUGIN_UNAVAILABLE")
    info = NM.VpnPluginInfo.new_from_file(str(path))
    if info.get_service() != PREFIX + kind:
        raise Refused("PLUGIN_UNAVAILABLE")
    plugin = info.load_editor_plugin()
    if not plugin.get_capabilities() & NM.VpnEditorPluginCapability.IMPORT:
        raise Refused("PLUGIN_UNAVAILABLE")
    return plugin

def read_selected(path):
    # Bind one exact local regular file, without following any path symlink.
    from enterprise_file_picker import validate
    path = validate(path)
    with ExitStack() as stack:
        fd = os.open("/", os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC)
        stack.callback(os.close, fd)
        for component in Path(path).parts[1:-1]:
            fd = os.open(component, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC, dir_fd=fd)
            stack.callback(os.close, fd)
        file_fd = os.open(Path(path).name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC, dir_fd=fd)
        stack.callback(os.close, file_fd)
        before = os.fstat(file_fd)
        if not stat.S_ISREG(before.st_mode) or not 0 < before.st_size <= LIMIT:
            raise Refused("INVALID_FILE")
        with os.fdopen(os.dup(file_fd), "rb") as f:
            blob = f.read(LIMIT + 1)
        after = os.fstat(file_fd)
        if len(blob) != before.st_size or (before.st_size,before.st_mtime_ns,before.st_ctime_ns) != (after.st_size,after.st_mtime_ns,after.st_ctime_ns):
            raise Refused("INVALID_FILE")
        return blob, Path(path).name

def unpack_connection(payload):
    if not 0 < len(payload) <= LIMIT:
        raise Refused("IMPORT_REFUSED")
    v = GLib.Variant.new_from_bytes(GLib.VariantType.new("a{sa{sv}}"), GLib.Bytes.new(payload), False)
    if not v.is_normal_form():
        raise Refused("IMPORT_REFUSED")
    return NM.SimpleConnection.new_from_dbus(v)

def validate_import(connection, kind, allow_material=False):
    vpn = connection.get_setting_vpn()
    if not vpn or vpn.get_service_type() != PREFIX + kind:
        raise Refused("IMPORT_REFUSED")
    settings = connection.to_dbus(NM.ConnectionSerializationFlags.ALL).unpack()
    if set(settings) - {"connection", "vpn", "ipv4", "ipv6", "proxy"}:
        raise Refused("IMPORT_REFUSED")
    # No implicit certificate stores, external helper scripts, or generated
    # temp artifact dependencies. Native plugin owns conversion, policy
    # refuses rather than producing profiles with broken material references.
    for key, value in settings.get("vpn", {}).get("data", {}).items():
        if kind=="openvpn" and key=="static-key-direction" and value not in ("","0","1"):
            raise Refused("IMPORT_REFUSED")
        if allow_material and kind=="openvpn" and key in material.MATERIAL_KEYS:
            continue
        if value and ((FILE_KEYS.search(key) and key.lower() not in SCALARS)
                      or value.startswith(("/", "~", "file:", "pkcs11:"))
                      or "../" in value or "\\" in value):
            raise Refused("EXTERNAL_MATERIAL")
    if settings.get("proxy", {}).get("pac-script") or settings.get("proxy", {}).get("pac-url"):
        raise Refused("EXTERNAL_MATERIAL")
    return connection

def preflight_openvpn(blob):
    # Native OpenVPN importer reads HTTP/SOCKS proxy auth files itself.
    # They need a separate explicit credential flow; don't let a reference
    # cause even a sandbox-local file read. auth-user-pass filename is
    # silently ignored by the native importer, so refuse that too.
    if b"\x00" in blob:
        raise Refused("IMPORT_REFUSED")
    for line in blob.decode("utf-8",errors="surrogateescape").splitlines():
        try:args=shlex.split(line,comments=True,posix=True)
        except ValueError:raise Refused("IMPORT_REFUSED") from None
        if not args:continue
        directive=args[0].removeprefix("--")
        if (directive=="auth-user-pass" and len(args)>1 and not args[1].startswith(";")) or (
            directive in {"http-proxy","socks-proxy"} and len(args)>3 and
            args[3] not in {"stdin","auto"} and not args[3].startswith(";")):
            raise Refused("EXTERNAL_MATERIAL")

def child(kind, suffix):
    # Runs in an inaccessible private filesystem with no network/DBus/home.
    try:
        if not re.fullmatch(r"\.[A-Za-z0-9]{1,12}", suffix):
            raise Refused("INVALID_FILE")
        blob = sys.stdin.buffer.read(LIMIT + 1)
        if not 0 < len(blob) <= LIMIT:
            raise Refused("INVALID_FILE")
        if kind=="openvpn":preflight_openvpn(blob)
        path = "/tmp/selected" + suffix
        fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        with os.fdopen(fd,"wb") as f:
            f.write(blob)
        plugin = NM.VpnEditorPlugin.load("/plugin.so", PREFIX + kind)
        if not plugin.get_capabilities() & NM.VpnEditorPluginCapability.IMPORT:
            raise Refused("PLUGIN_UNAVAILABLE")
        connection = validate_import(plugin.import_(path), kind, True)
        # Some installed importers return incomplete connection/IP defaults,
        # which the standard editor fills before serializing.
        top=connection.get_setting_connection()
        if not top.get_id():
            top.set_property("id",PLUGINS[kind]+" import")
        top.set_property("type","vpn")
        top.set_property("uuid",str(uuid.uuid4()))
        top.set_property("autoconnect",False)
        ip4=connection.get_setting_ip4_config()
        if ip4 and not ip4.get_method():
            ip4.set_property("method","auto")
        connection.normalize()
        generated=material.capture_generated(connection,kind,path)
        payload = connection.to_dbus(NM.ConnectionSerializationFlags.ALL).get_data_as_bytes().get_data()
        if len(payload)>LIMIT:
            raise Refused("IMPORT_REFUSED")
        sys.stdout.buffer.write(material.pack(payload,generated))
        return 0
    except (Refused,material.MaterialError) as e:
        return 73 if str(e)=="EXTERNAL_MATERIAL" else 65
    except (GLib.Error, OSError, ValueError, TypeError):
        return 65

def prepare(kind, blob, name):
    suffix = Path(name).suffix
    if kind not in PLUGINS or not re.fullmatch(r"\.[A-Za-z0-9]{1,12}",suffix):
        raise Refused("INVALID_FILE")
    # Only installed public software is mounted; no host /etc, /run,
    # home, selected-file parent, other user files or host network.
    command = ["/usr/bin/bwrap","--unshare-all","--die-with-parent","--new-session",
        "--uid","0","--gid","0","--clearenv","--ro-bind","/usr","/usr","--symlink","usr/lib64","/lib64",
        "--symlink","usr/lib","/lib","--symlink","usr/bin","/bin",
        "--dev","/dev","--tmpfs","/tmp","--dir","/home/import",
        "--setenv","HOME","/home/import","--setenv","XDG_CONFIG_HOME","/home/import",
        "--setenv","XDG_DATA_HOME","/home/import","--setenv","XDG_CACHE_HOME","/home/import",
        "--setenv","PATH","/usr/bin","--setenv","LC_ALL","C.UTF-8",
        "--ro-bind",str(Path(__file__).resolve()),"/import.py",
        "--ro-bind",str(Path(material.__file__).resolve()),"/vpn_import_material.py",
        "/usr/bin/python3","-B","/import.py","--isolated",kind,suffix]
    try:
        # libnm requires root-owned plugin files. The sandbox user namespace
        # remaps host root to nobody; copy only the exact trusted installed
        # plugin into the private namespace (UID 0 here is not host root).
        trusted_plugin(kind)
        plugin_path="/usr/lib64/NetworkManager/libnm-vpn-plugin-"+kind+".so"
        fd=os.open(plugin_path,os.O_RDONLY|os.O_NOFOLLOW|os.O_CLOEXEC)
        try:
            st=os.fstat(fd)
            if not stat.S_ISREG(st.st_mode) or st.st_uid!=0 or st.st_mode&0o022:
                raise Refused("PLUGIN_UNAVAILABLE")
            command[1:1]=["--perms","0555","--ro-bind-data",str(fd),"/plugin.so"]
            out = subprocess.run(command,input=blob,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL,
                                 timeout=15,check=False,pass_fds=(fd,))
        finally:
            os.close(fd)
    except (OSError,subprocess.TimeoutExpired):
        raise Refused("ISOLATION_UNAVAILABLE") from None
    if out.returncode != 0:
        raise Refused({73:"EXTERNAL_MATERIAL",65:"IMPORT_REFUSED"}.get(out.returncode,"ISOLATION_UNAVAILABLE"))
    raw,generated=material.unpack(out.stdout)
    connection = validate_import(unpack_connection(raw),kind,True)
    refs=material.refs(connection,kind)
    if not set(generated)<=set(refs):
        raise Refused("IMPORT_REFUSED")
    for key,blob in generated.items():
        material.check_material(key,blob)
    setting = connection.get_setting_connection()
    if not setting or setting.get_connection_type() != "vpn":
        raise Refused("IMPORT_REFUSED")
    # New profile and independent ownership; no old UUID/permissions/controller.
    name = Path(name).stem
    if not SAFE_NAME.fullmatch(name):
        name = PLUGINS[kind] + " imported VPN"
    # Whitelist connection-level fields rather than bringing implicit
    # secondary activators or controller relationships into the new profile.
    fresh=NM.SettingConnection.new()
    fresh.set_property("id",name)
    fresh.set_property("uuid",str(uuid.uuid4()))
    fresh.set_property("type","vpn")
    fresh.set_property("autoconnect",False)
    fresh.add_permission("user",pwd.getpwuid(os.getuid()).pw_name,None)
    connection.remove_setting(NM.SettingConnection)
    connection.add_setting(fresh)
    connection.normalize()
    if not connection.verify():
        raise Refused("IMPORT_REFUSED")
    return connection,generated,{k:v for k,v in refs.items() if k not in generated}

def parse(kind,blob,name):
    """Legacy standalone-only caller. UI explicitly prepares material."""
    connection,generated,missing=prepare(kind,blob,name)
    if generated or missing:
        raise Refused("EXTERNAL_MATERIAL")
    return connection

def save_with_material(connection,materials,native,root=None):
    kind=connection.get_setting_vpn().get_service_type().removeprefix(PREFIX)
    refs=material.refs(connection,kind)
    if set(refs)!=set(materials):
        raise Refused("EXTERNAL_MATERIAL")
    if not materials:
        return save(connection,native)
    identity=connection.get_setting_connection().get_uuid()
    custody=material.Custody(identity,materials,refs,root)
    try:
        paths=custody.install()
        vpn=connection.get_setting_vpn()
        for key,path in paths.items():
            vpn.add_data_item(key,path)
        if not connection.verify():
            raise Refused("IMPORT_REFUSED")
        # Receipt is durable before dispatch; after this line, uncertainty
        # retains assets to avoid dangling paths if the actual Add succeeded.
        custody.before_dispatch()
        result=save(connection,native)
        try: custody.complete()
        except (material.MaterialError,OSError): raise Refused("OUTCOME_UNKNOWN") from None
        return result
    finally:
        custody.abort()

def save(connection,native):
    from wifi_profiles import value, groups, encode
    settings=connection.to_dbus(NM.ConnectionSerializationFlags.ALL)
    before=groups(settings)
    c=before["connection"]
    identity=value(c,"uuid")
    # Existing Native owner, AddConnection2 disk + BLOCK_AUTOCONNECT.
    path=native.add(settings)
    observed,_=native.read(path,[])
    read=observed["connection"]
    observed_connection=NM.SimpleConnection.new_from_dbus(encode(observed))
    observed_connection.normalize()
    exact=connection.compare(observed_connection,NM.SettingCompareFlags.IGNORE_SECRETS)
    if (not exact or value(read,"uuid")!=identity or value(read,"type")!="vpn" or
        value(read,"id")!=value(c,"id") or value(read,"autoconnect",True) or
        value(observed["vpn"],"service-type")!=value(before["vpn"],"service-type") or
        value(observed["vpn"],"data",{})!=value(before["vpn"],"data",{}) or
        path in native.active_paths()):
        raise Refused("OUTCOME_UNKNOWN")
    return "SAVED_INACTIVE"

def run_dialog():
    from enterprise_file_picker import prefer_native_wayland, show_over_deck
    prefer_native_wayland()
    gi.require_version("Gtk","3.0")
    from gi.repository import Gtk
    if not Gtk.init_check([])[0]:
        raise Refused("PICKER_UNAVAILABLE")
    select=Gtk.Dialog(title="Import Saved VPN Configuration")
    select.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Choose File",Gtk.ResponseType.OK)
    box=select.get_content_area()
    box.add(Gtk.Label(label="Choose an installed VPN provider. No connection will be activated."))
    combo=Gtk.ComboBoxText()
    for kind, label in PLUGINS.items():
        try:
            trusted_plugin(kind)
        except (GLib.Error,Refused,OSError):
            continue
        combo.append(kind,label)
    combo.set_active(0)
    box.add(combo)
    show_over_deck(select,"post-apollo-vpn-import")
    select.show_all()
    try:
        if select.run()!=Gtk.ResponseType.OK:
            return "CANCELLED"
        kind=combo.get_active_id()
    finally:
        select.destroy()
    if not kind:
        raise Refused("PLUGIN_UNAVAILABLE")
    picker=Gtk.FileChooserDialog(title="Choose VPN configuration",action=Gtk.FileChooserAction.OPEN)
    picker.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Choose",Gtk.ResponseType.OK)
    picker.set_local_only(True);picker.set_select_multiple(False);picker.set_create_folders(False)
    show_over_deck(picker,"post-apollo-vpn-import")
    try:
        path=picker.get_filename() if picker.run()==Gtk.ResponseType.OK else None
    finally:
        picker.destroy()
    if not path:
        return "CANCELLED"
    blob,name=read_selected(path)
    connection,materials,missing=prepare(kind,blob,name)
    del blob
    # A reference in the configuration is never permission to read that
    # path. User explicitly selects each exact dependency; repeated
    # reference strings can reuse the same explicitly selected bytes.
    selected={}
    for key,reference in missing.items():
        if reference not in selected:
            dependency=Gtk.FileChooserDialog(title="Choose OpenVPN "+key+" material", action=Gtk.FileChooserAction.OPEN)
            dependency.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Choose",Gtk.ResponseType.OK)
            dependency.set_local_only(True);dependency.set_select_multiple(False);dependency.set_create_folders(False)
            hint=Path(reference).name
            if not SAFE_NAME.fullmatch(hint):hint=key
            label=Gtk.Label(label="Select the referenced "+key+" file ("+hint+") yourself. No other file will be read.")
            label.set_line_wrap(True);label.show()
            dependency.set_extra_widget(label)
            show_over_deck(dependency,"post-apollo-vpn-import")
            try:
                choice=dependency.get_filename() if dependency.run()==Gtk.ResponseType.OK else None
            finally:
                dependency.destroy()
            if not choice:
                return "CANCELLED"
            selected[reference]=read_selected(choice)[0]
        materials[key]=material.check_material(key,selected[reference])
    del selected
    review=Gtk.MessageDialog(message_type=Gtk.MessageType.QUESTION,buttons=Gtk.ButtonsType.NONE,
                             text="Save imported VPN profile?")
    review.format_secondary_text("Profile: "+connection.get_setting_connection().get_id()+
        "\nProvider: "+PLUGINS[kind]+"\nSaved inactive for this user, automatic connection disabled.\n"
        "Imported credentials are not displayed. Saving passes the profile to NetworkManager."+
        ("\n"+str(len(materials))+" certificate/key material item(s) will be stored privately for this profile." if materials else ""))
    review.add_buttons("_Cancel",Gtk.ResponseType.CANCEL,"_Save",Gtk.ResponseType.OK)
    show_over_deck(review,"post-apollo-vpn-import")
    try:
        approved=review.run()==Gtk.ResponseType.OK
    finally:
        review.destroy()
    if not approved:
        return "CANCELLED"
    from wifi_profiles import Native
    try:
        return save_with_material(connection,materials,Native())
    except material.MaterialError as e:
        return str(e)
    except (Refused,GLib.Error,OSError,ValueError,TypeError,KeyError):
        return "OUTCOME_UNKNOWN"

def main():
    if len(sys.argv)==4 and sys.argv[1]=="--isolated":
        return child(sys.argv[2],sys.argv[3])
    if len(sys.argv)!=1:
        return 65
    # No exception strings or input content are ever returned to QML/logs.
    try:
        result=run_dialog()
    except (Refused,material.MaterialError) as e:
        result=str(e)
    except (GLib.Error,OSError,ValueError,TypeError,ImportError,KeyError,AttributeError,RuntimeError):
        result="IMPORT_REFUSED"
    print(json.dumps({"code":result}),flush=True)
    return 0

if __name__=="__main__":
    raise SystemExit(main())
