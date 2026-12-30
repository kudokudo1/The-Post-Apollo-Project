#!/usr/bin/env python3
"""Synthetic native notifications on private D-Bus; no browser/network."""
import os,sys,dbus,json,base64,struct,zlib
from pathlib import Path
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
if os.environ.get('PA_NOTIFICATION_PRIVATE_BUS')!='YES_SYNTHETIC_ONLY':sys.exit(3)
DBusGMainLoop(set_as_default=True);bus=dbus.SessionBus();iface='org.freedesktop.Notifications';proxy=dbus.Interface(bus.get_object(iface,'/org/freedesktop/Notifications'),iface)
def chunk(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
def png(w,h,c):return base64.b64encode(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+bytes(c)*w)*h))+chunk(b'IEND',b'')).decode()
def metadata(id,title,event='upload'):
 return json.dumps(dict(version=1,videoUrl='https://youtu.be/'+id,channelId='UC'+'A'*22,creator='Synthetic Creator',videoTitle=title,eventType=event,creatorAvatarPng=png(24,24,(40,120,255)),videoThumbnailPng=png(120,68,(255,50,35))))
def emit(title,body,metadata='',actions=()):
 hints={'x-kde-origin-name':'https://www.youtube.com'}
 if metadata:hints['x-post-apollo-youtube-media-v1']=metadata
 return proxy.Notify('Brave',dbus.UInt32(0),'brave-browser',title,body,dbus.Array(actions,signature='s'),dbus.Dictionary(hints,signature='sv'),dbus.Int32(18000))
unknown=emit('Native unavailable title','Native body, not a video link')
archive=emit('Native archived title','Secondary body',metadata('ARCHIVE_ab1','Archived video'))
live=emit('Native live title','Secondary body',metadata('LIVE_video1','Live video'),('default','Open'))
loop=GLib.MainLoop();action=False
def signal(nid,key):
 global action
 if int(nid)==int(live) and str(key)=='default':action=True;print('YOUTUBE_NATIVE_DEFAULT',flush=True)
bus.add_signal_receiver(signal,signal_name='ActionInvoked',dbus_interface=iface)
print('YOUTUBE_SYNTHETIC_READY',flush=True)
path=Path(os.environ['XDG_RUNTIME_DIR'])/'youtube-open-argv'
def check():
 if path.exists():
  args=path.read_text().splitlines();assert args==['https://www.youtube.com/watch?v=ARCHIVE_ab1'],args
  assert action, 'native default not invoked first';print('YOUTUBE_EXACT_ARCHIVE_ARGV',flush=True);loop.quit();return False
 return True
GLib.timeout_add(100,check);GLib.timeout_add_seconds(25,lambda:loop.quit() or False);loop.run()
