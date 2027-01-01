#!/usr/bin/env python3
"""Private synthetic BlueFerry + BlueZ exact-profile and delivery witnesses."""
import os,sys,dbus,dbus.service,base64,json
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
from pathlib import Path
if os.environ.get("PA_NOTIFICATION_PRIVATE_BUS")!="YES_SYNTHETIC_ONLY":sys.exit(3)
DBusGMainLoop(set_as_default=True)
bus=dbus.SessionBus()
profile="11111111-1111-4111-8111-111111111111"
unrelated="22222222-2222-4222-8222-222222222222"
mac="02:00:00:00:00:11"
class Provider(dbus.service.Object):
    @dbus.service.method("io.weirdware.BlueFerry.Messages1",in_signature="",out_signature="s")
    def GetStatus(self): return json.dumps({"api_version":2,"daemon":True,"map":True,"pbap":True,"phone_profile_id":profile})
class Bluez(dbus.service.Object):
    @dbus.service.method("org.freedesktop.DBus.ObjectManager",in_signature="",out_signature="a{oa{sa{sv}}}")
    def GetManagedObjects(self):
        return {dbus.ObjectPath("/org/bluez/hci0/dev_02_00_00_00_00_11"):{"org.bluez.Device1":{"Address":dbus.String(mac),"Paired":dbus.Boolean(True),"Connected":dbus.Boolean(True),"Alias":dbus.String("Synthetic iPhone")}}}
provider=Provider(dbus.service.BusName("io.weirdware.BlueFerry",bus=bus),"/io/weirdware/BlueFerry")
bluez=Bluez(dbus.service.BusName("org.bluez",bus=bus),"/")
config=Path(os.environ["XDG_CONFIG_HOME"])/"blueferry"
config.mkdir(mode=0o700)
path=config/"local.env"
path.write_text(f"BLUEFERRY_PROFILE_ID={profile}\nBLUEFERRY_MAC={mac}\n")
path.chmod(0o600)
state=Path(os.environ["XDG_STATE_HOME"])/"post-apollo"
state.mkdir(mode=0o700)
path=state/"social-phone-nicknames.json"
path.write_text(json.dumps({"schema":"post-apollo.phone.nicknames.v0","profiles":{profile:"Registered Synthetic iPhone",unrelated:"Wrong iPhone"}}))
path.chmod(0o600)
iface="org.freedesktop.Notifications"
proxy=dbus.Interface(bus.get_object(iface,"/org/freedesktop/Notifications"),iface)
p=Path(os.environ["XDG_RUNTIME_DIR"])/"synthetic-contact.png"
p.write_bytes(base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAIAAABvFaqvAAAAH0lEQVR4nGNwmfmfKohh1KBRg0YNGjVo1KBRgwbeIAAMyC89FeSE8AAAAABJRU5ErkJggg=="))
hint="x-post-apollo-phone-profile-v1"
for title,hints,actions in [
    ("Synthetic legacy",{},["default","Open conversation"]),
    ("Synthetic nonmessage",{},["default","Open"]),
    ("Synthetic wrong profile",{hint:unrelated},["default","Open conversation"]),
    ("Synthetic registered app",{hint:profile},["default","Open"]),
    ("Synthetic registered",{hint:profile,"image-path":p.as_uri()},["default","Open conversation"])
]:
    proxy.Notify("BlueFerry",dbus.UInt32(0),"phone-symbolic",title,"Synthetic metadata only",dbus.Array(actions,signature="s"),dbus.Dictionary(hints,signature="sv"),dbus.Int32(12000))
print("SYNTHETIC_BLUEFERRY_READY",flush=True)
GLib.MainLoop().run()
