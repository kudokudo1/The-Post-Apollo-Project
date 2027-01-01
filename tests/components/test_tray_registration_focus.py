"""Exact native D-Bus owner and bounded focus policy, never a live compositor."""
import importlib.util
import os
import threading
import unittest
from pathlib import Path
from gi.repository import Gio, GLib

spec=importlib.util.spec_from_file_location("focus",Path(__file__).resolve().parents[2]/"scripts/tray/chatgpt_focus.py")
f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
N=":1.777";P="/StatusNotifierItem"

def tree(pid=99,id=201,visible=True,cls="Chatgpt",extra=()):
    return {"type":"root","nodes":[{"type":"con","nodes":[],"floating_nodes":[],"window":22,
        "id":id,"pid":pid,"visible":visible,"window_properties":{"class":cls}},*extra]}

class Fake:
    def __init__(self):
        self.pid=99;self.identity=(99,200);self.sock=("private",1,2);self.nodes=tree();self.actions=[];self.calls=[]
    def owner(self,*args):self.calls.append("owner");return self.pid
    def process(self,pid):return self.identity if pid==99 else None
    def socket(self):return self.sock
    def tree(self,sock):return self.nodes
    def focus(self,sock,id):self.actions.append(id);return f.FOCUSED

class Policy(unittest.TestCase):
    def run_route(self,n):return f.route(N+P,N,P,n)
    def test_one_window_only(self):
        n=Fake();self.assertEqual(self.run_route(n),f.FOCUSED);self.assertEqual(n.actions,[201]);self.assertEqual(len(n.calls),3)
    def test_spoof_wrong_executable_owner(self):
        n=Fake();n.identity=None
        self.assertEqual(self.run_route(n),f.FALLBACK);self.assertFalse(n.actions)
    def test_wrong_pid_or_class_or_hidden_or_multiple(self):
        for t in [tree(pid=100),tree(cls="Chromium"),tree(visible=False),tree(extra=tree(id=202)["nodes"])]:
            n=Fake();n.nodes=t
            self.assertEqual(self.run_route(n),f.FALLBACK);self.assertFalse(n.actions)
    def test_invalid_registration(self):
        for a,s,p in [("","foo",P),("foo"+P,"foo",P),(":1.888"+P,N,P),("",N,"/wrong")]:
            n=Fake();self.assertEqual(f.route(a,s,p,n),f.FALLBACK);self.assertFalse(n.calls)
    def test_pid_reuse(self):
        n=Fake()
        def read(s):n.identity=(99,201);return tree()
        n.tree=read
        self.assertEqual(self.run_route(n),f.FALLBACK);self.assertFalse(n.actions)
    def test_disconnect_or_owner_change(self):
        for changed in [None,100]:
            n=Fake()
            def read(s):n.pid=changed;return tree()
            n.tree=read
            self.assertEqual(self.run_route(n),f.FALLBACK);self.assertFalse(n.actions)
    def test_mapped_generation_or_socket_change(self):
        n=Fake()
        def read(s):n.sock=("private",1,3);return tree()
        n.tree=read
        self.assertEqual(self.run_route(n),f.FALLBACK);self.assertFalse(n.actions)
        n=Fake();calls=[]
        def changed(s):calls.append(1);return tree(id=201 if len(calls)==1 else 202)
        n.tree=changed
        self.assertEqual(self.run_route(n),f.FALLBACK);self.assertFalse(n.actions)
    def test_unknown_after_dispatch(self):
        n=Fake()
        def fail(*v):raise TimeoutError()
        n.focus=fail
        self.assertEqual(self.run_route(n),f.UNKNOWN)

class PrivateBus(unittest.TestCase):
    def test_exact_real_unique_names_and_registered_path(self):
        self.assertEqual(os.environ.get("PA_TRAY_PRIVATE_WITNESS"),"1","run only under private dbus-run-session")
        self.assertTrue(os.environ.get("DBUS_SESSION_BUS_ADDRESS"))
        flags=Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT|Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION
        address=os.environ["DBUS_SESSION_BUS_ADDRESS"]
        watcher=Gio.DBusConnection.new_for_address_sync(address,flags,None,None)
        first=Gio.DBusConnection.new_for_address_sync(address,flags,None,None)
        second=Gio.DBusConnection.new_for_address_sync(address,flags,None,None)
        a=first.get_unique_name();b=second.get_unique_name()
        self.assertNotEqual(a,b)
        watcher.call_sync(f.BUS,"/org/freedesktop/DBus",f.BUS,"RequestName",GLib.Variant("(su)",(f.WATCHER,0)),
            GLib.VariantType.new("(u)"),Gio.DBusCallFlags.NONE,500,None)
        node=Gio.DBusNodeInfo.new_for_xml("""<node><interface name="org.kde.StatusNotifierWatcher">
            <property name="RegisteredStatusNotifierItems" type="as" access="read"/>
            </interface></node>""")
        records=[a+P,b+"/Other"]
        reg=watcher.register_object("/StatusNotifierWatcher",node.interfaces[0],None,
            lambda *args:GLib.Variant("as",records),None)
        loop=GLib.MainLoop();t=threading.Thread(target=loop.run,daemon=True);t.start()
        try:
            n=f.Native()
            self.assertEqual(n.owner(a+P,a),os.getpid())
            self.assertEqual(n.owner(b+"/Other",b),os.getpid())
            self.assertIsNone(n.owner(a+"/Other",a))
            self.assertIsNone(n.owner(b+P,b))
            records.remove(a+P)
            self.assertIsNone(n.owner(a+P,a))
            # Real connection disappears; watcher may have stale registration.
            records.append(a+P);first.close_sync(None)
            with self.assertRaises(GLib.Error):n.owner(a+P,a)
        finally:
            loop.quit();t.join(1);watcher.unregister_object(reg)
            for bus in (watcher,first,second):
                if not bus.is_closed():bus.close_sync(None)

if __name__=="__main__":unittest.main()
