#!/usr/bin/env python3
"""Synthetic native reply sender; invoke only on the dedicated test bus."""
import os,sys,dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
if os.environ.get('PA_NOTIFICATION_PRIVATE_BUS')!='YES_SYNTHETIC_ONLY':sys.exit(3)
DBusGMainLoop(set_as_default=True)
bus=dbus.SessionBus(); iface='org.freedesktop.Notifications'
proxy=dbus.Interface(bus.get_object(iface,'/org/freedesktop/Notifications'),iface)
assert 'inline-reply' in proxy.GetCapabilities(),proxy.GetCapabilities()
loop=GLib.MainLoop(); expected='Synthetic reply ☀'; received=[]
def reply(nid,body):
 if int(nid)==int(event):
  received.append(str(body));print('SYNTHETIC_REPLY_RECEIVED='+str(body),flush=True);loop.quit()
bus.add_signal_receiver(reply,signal_name='NotificationReplied',dbus_interface=iface)
plain=proxy.Notify('Synthetic NoReply',dbus.UInt32(0),'','Synthetic unsupported','No native reply capability',dbus.Array([],signature='s'),dbus.Dictionary({'category':'im.received'},signature='sv'),dbus.Int32(30000))
stale=proxy.Notify('Synthetic Replaced',dbus.UInt32(0),'','Old','Old message',dbus.Array(['inline-reply','Reply'],signature='s'),dbus.Dictionary({'category':'im.received','resident':dbus.Boolean(True)},signature='sv'),dbus.Int32(30000))
proxy.Notify('Synthetic Replaced',dbus.UInt32(stale),'','Changed','Replacement message',dbus.Array([],signature='s'),dbus.Dictionary({'category':'im.received','resident':dbus.Boolean(True)},signature='sv'),dbus.Int32(30000))
event=proxy.Notify('Synthetic Chat',dbus.UInt32(0),'','Synthetic sender','Synthetic message',dbus.Array(['inline-reply','Reply'],signature='s'),dbus.Dictionary({'category':'im.received','resident':dbus.Boolean(True),'x-kde-reply-placeholder-text':'Reply here'},signature='sv'),dbus.Int32(30000))
print('SYNTHETIC_REPLY_READY',flush=True)
GLib.timeout_add_seconds(20,lambda:loop.quit() or False);loop.run()
assert received==[expected],received
