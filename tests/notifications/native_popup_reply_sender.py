#!/usr/bin/python3
"""Private synthetic sender; never contacts a real messaging provider."""
import os, sys, dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
if os.environ.get("PA_NOTIFICATION_PRIVATE_BUS")!="YES_SYNTHETIC_ONLY": sys.exit(3)
DBusGMainLoop(set_as_default=True)
bus=dbus.SessionBus(); iface="org.freedesktop.Notifications"
proxy=dbus.Interface(bus.get_object(iface,"/org/freedesktop/Notifications"),iface)
assert "inline-reply" in proxy.GetCapabilities()
loop=GLib.MainLoop(); received=[]
def notify(source, actions, title):
    return proxy.Notify(source,dbus.UInt32(0),"",title,"Synthetic notification only",
        dbus.Array(actions,signature="s"),dbus.Dictionary({"category":"im.received","resident":dbus.Boolean(True)},signature="sv"),dbus.Int32(30000))
def replied(nid,body):
    received.append((int(nid),str(body)))
    print("SYNTHETIC_POPUP_REPLY="+str(body),flush=True)
    loop.quit()
bus.add_signal_receiver(replied,signal_name="NotificationReplied",dbus_interface=iface)
phone=notify("BlueFerry",["inline-reply","Reply"],"Phone hold")
chat=notify("ChatGPT",[],"ChatGPT unsupported")
unsupported=notify("Discord",[],"Discord unsupported")
exact=None
print("SYNTHETIC_POPUP_UNSUPPORTED_READY",flush=True)
def admit_exact():
    global exact
    exact=notify("Discord",["inline-reply","Reply"],"Discord synthetic native capability")
    print("SYNTHETIC_POPUP_READY",flush=True)
    return False
GLib.timeout_add(2000,admit_exact)
GLib.timeout_add_seconds(25,lambda:loop.quit() or False);loop.run()
assert received==[(int(exact),"Synthetic popup reply ☀")], received
