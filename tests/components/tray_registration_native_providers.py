"""Disposable providers against the actual patched Quickshell watcher."""
import os
import subprocess
import sys
import time
from pathlib import Path
from gi.repository import Gio, GLib

def main():
    assert os.environ.get("PA_TRAY_PRIVATE_WITNESS")=="1"
    qs,fixture,xml=sys.argv[1:]
    env=dict(os.environ,QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software")
    flags=Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT|Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION
    add=os.environ["DBUS_SESSION_BUS_ADDRESS"]
    bus=Gio.DBusConnection.new_for_address_sync(add,flags,None,None)
    process=subprocess.Popen([qs,"--no-color","-p",fixture],env=env)
    loop=GLib.MainLoop()
    try:
        for _ in range(100):
            reply=bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus",
                "NameHasOwner",GLib.Variant("(s)",("org.kde.StatusNotifierWatcher",)),GLib.VariantType.new("(b)"),
                Gio.DBusCallFlags.NONE,200,None)
            if reply.unpack()[0]:break
            if process.poll() is not None:raise RuntimeError("quickshell exited")
            time.sleep(.05)
        else:raise RuntimeError("watcher absent")
        info=Gio.DBusNodeInfo.new_for_xml(Path(xml).read_text())
        values={"Category":GLib.Variant("s","ApplicationStatus"),"Id":GLib.Variant("s","chrome_status_icon_1"),
                "Title":GLib.Variant("s",""),"Status":GLib.Variant("s","Active"),"WindowId":GLib.Variant("u",0),
                "ItemIsMenu":GLib.Variant("b",False),"Menu":GLib.Variant("o","/NO_DBUSMENU"),
                "ToolTip":GLib.Variant("(sa(iiay)ss)",("",[],"",""))}
        for name in ("IconThemePath","IconName","OverlayIconName","AttentionIconName","AttentionMovieName"):
            values[name]=GLib.Variant("s","")
        for name in ("IconPixmap","OverlayIconPixmap","AttentionIconPixmap"):
            values[name]=GLib.Variant("a(iiay)",[])
        connections=[]
        for path in ("/StatusNotifierItem","/Other"):
            conn=Gio.DBusConnection.new_for_address_sync(add,flags,None,None)
            conn.register_object(path,info.interfaces[0],None,
                lambda _c,_s,_p,_i,prop:values[prop],None)
            conn.call_sync("org.kde.StatusNotifierWatcher","/StatusNotifierWatcher","org.kde.StatusNotifierWatcher",
                "RegisterStatusNotifierItem",GLib.Variant("(s)",(path,)),None,Gio.DBusCallFlags.NONE,500,None)
            connections.append(conn)
        def done():
            if process.poll() is None:return True
            loop.quit();return False
        GLib.timeout_add(50,done)
        GLib.timeout_add(10000,lambda:(loop.quit(),False)[1])
        loop.run()
        assert process.poll()==0,"native identity witness failed"
    finally:
        if process.poll() is None:process.kill();process.wait()
        bus.close_sync(None)
if __name__=="__main__":main()
