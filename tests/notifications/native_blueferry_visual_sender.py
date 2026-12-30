#!/usr/bin/env python3
"""Synthetic provider-compatible hint shape; never connects to BlueFerry."""
import os,sys,dbus,tempfile,base64,time
from pathlib import Path
if os.environ.get('PA_NOTIFICATION_PRIVATE_BUS')!='YES_SYNTHETIC_ONLY':sys.exit(3)
iface='org.freedesktop.Notifications';bus=dbus.SessionBus();proxy=dbus.Interface(bus.get_object(iface,'/org/freedesktop/Notifications'),iface)
# Deterministic tiny red PNG; no real contact or user image.
p=Path(os.environ['XDG_RUNTIME_DIR'])/'synthetic-contact.png'
p.write_bytes(base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAIAAABvFaqvAAAAH0lEQVR4nGNwmfmfKohh1KBRg0YNGjVo1KBRgwbeIAAMyC89FeSE8AAAAABJRU5ErkJggg=='))
for title,hints,actions in [('Synthetic no avatar',{},['default','Open conversation']),('Synthetic nonmessage',{},['default','Open']),('Synthetic avatar',{'image-path':p.as_uri()},['default','Open conversation'])]:
 proxy.Notify('BlueFerry',dbus.UInt32(0),'phone-symbolic',title,'Synthetic metadata only',dbus.Array(actions,signature='s'),dbus.Dictionary(hints,signature='sv'),dbus.Int32(12000))
print('SYNTHETIC_BLUEFERRY_READY',flush=True);time.sleep(5)
