#!/usr/bin/env python3
"""Synthetic freedesktop replacement; never access a real app or recipient."""
import os,sys,dbus,json,base64,struct,zlib
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
if os.environ.get('PA_NOTIFICATION_PRIVATE_BUS')!='YES_SYNTHETIC_ONLY':sys.exit(3)
DBusGMainLoop(set_as_default=True);bus=dbus.SessionBus();iface='org.freedesktop.Notifications';proxy=dbus.Interface(bus.get_object(iface,'/org/freedesktop/Notifications'),iface)
def chunk(k,d):return struct.pack('>I',len(d))+k+d+struct.pack('>I',zlib.crc32(k+d))
png=base64.b64encode(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',8,8,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\0'+b'\x20\x80\xff'*8)*8))+chunk(b'IEND',b'')).decode()
def emit(replaces,title,body,preview=False):
 hints={'category':'im.received','resident':dbus.Boolean(True)}
 if preview:hints['x-post-apollo-attachment-previews-v1']=json.dumps({'version':1,'count':1,'items':[{'index':1,'png':png}]})
 return proxy.Notify('Synthetic Rolling',dbus.UInt32(replaces),'',title,body,dbus.Array(['inline-reply','Reply','default','Open'],signature='s'),dbus.Dictionary(hints,signature='sv'),dbus.Int32(30000))
independent=emit(0,'Shared title','Independent message');target=emit(0,'Shared title','Initial target');print('ROLLING_READY',flush=True)
loop=GLib.MainLoop()
def replace():
 result=emit(target,'Updated title','Updated target with photo',True);assert int(result)==int(target);print('ROLLING_REPLACED',flush=True);return False
GLib.timeout_add(3000,replace);GLib.timeout_add_seconds(15,lambda:loop.quit() or False);loop.run()
