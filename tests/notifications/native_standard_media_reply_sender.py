#!/usr/bin/env python3
"""Fictional standard native image/reply source on dedicated private D-Bus only."""
import os, sys, dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
if os.environ.get('PA_NOTIFICATION_PRIVATE_BUS')!='YES_SYNTHETIC_ONLY':sys.exit(3)
DBusGMainLoop(set_as_default=True);bus=dbus.SessionBus();iface='org.freedesktop.Notifications'
proxy=dbus.Interface(bus.get_object(iface,'/org/freedesktop/Notifications'),iface)
assert 'inline-reply' in proxy.GetCapabilities()
loop=GLib.MainLoop();received=[];chat=0

def image(rgb):
    return dbus.Struct((dbus.Int32(32),dbus.Int32(18),dbus.Int32(96),dbus.Boolean(False),dbus.Int32(8),dbus.Int32(3),dbus.ByteArray(bytes(rgb)*32*18)),signature='iiibiiay')
def notify(source,replaces,title,body,hints,reply=False):
    return proxy.Notify(source,dbus.UInt32(replaces),'',title,body,dbus.Array(['inline-reply','Reply'] if reply else [],signature='s'),dbus.Dictionary(hints,signature='sv'),dbus.Int32(30000))

def first():
    notify('Brave',0,'Synthetic standard YouTube','Synthetic uploaded video',{'x-kde-origin-name':'https://www.youtube.com','image-data':image((20,220,70))})
    print('STANDARD_MEDIA_YOUTUBE',flush=True);return False

def message():
    global chat
    chat=notify('Discord',0,'Synthetic standard chat','Uploaded image n_9235.png',{'category':'im.received','resident':dbus.Boolean(True),'image-data':image((220,35,70))},True)
    print('STANDARD_MEDIA_CHAT',flush=True);return False

def replace():
    assert chat
    notify('Discord',chat,'Synthetic standard chat','Synthetic revised message',{'category':'im.received','resident':dbus.Boolean(True),'image-data':image((220,35,70))},True)
    print('STANDARD_MEDIA_REVISED',flush=True);return False

def reply(nid,body):
    received.append((int(nid),str(body)));print('STANDARD_MEDIA_REPLY',flush=True);loop.quit()
bus.add_signal_receiver(reply,signal_name='NotificationReplied',dbus_interface=iface)
GLib.timeout_add(50,first);GLib.timeout_add(4500,message);GLib.timeout_add(10000,replace)
GLib.timeout_add_seconds(25,lambda:loop.quit() or False);loop.run()
assert received==[(int(chat),'Synthetic explicit reply')],received
