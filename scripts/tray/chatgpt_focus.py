#!/usr/bin/python3
"""Explicit clicked-item focus only; never launch, close or inspect app content."""
import json
import os
import re
import stat
import subprocess
import sys
from pathlib import Path

FOCUSED, FALLBACK, UNKNOWN = 0, 10, 11
EXECUTABLE = "/usr/lib/chatgpt/ChatGPT"
WATCHER = "org.kde.StatusNotifierWatcher"
BUS = "org.freedesktop.DBus"
SERVICE_RE = re.compile(r":\d+\.\d+\Z")
PATH_RE = re.compile(r"/(?:[A-Za-z0-9_]+(?:/[A-Za-z0-9_]+)*)?\Z")

def unique_registration(address,service,path):
    # Deliberately refuse replaceable well-known names and malformed arguments.
    return (isinstance(service,str) and bool(SERVICE_RE.fullmatch(service))
            and isinstance(path,str) and bool(PATH_RE.fullmatch(path))
            and len(path)<=256
            and (address==service+path or (path=="/StatusNotifierItem" and address==service)))

def mapped_window(tree,pid):
    if not isinstance(tree,dict) or tree.get("type")!="root": return None
    candidates=[]
    stack=[(tree,0)]
    while stack:
        n,depth=stack.pop()
        if not isinstance(n,dict) or depth>80: return None
        props=n.get("window_properties") or {}
        if (n.get("type") in ("con","floating_con") and n.get("visible") is True
                and type(n.get("window")) is int and n["window"]>0
                and type(n.get("pid")) is int and n["pid"]==pid
                and isinstance(props,dict) and str(props.get("class","")).casefold()=="chatgpt"):
            if type(n.get("id")) is not int or n["id"]<=0: return None
            candidates.append(n["id"])
        for field in ("nodes","floating_nodes"):
            children=n.get(field,[])
            if not isinstance(children,list): return None
            stack.extend((c,depth+1) for c in children)
        if len(stack)>100000: return None
    return candidates[0] if len(candidates)==1 else None

def process_identity(pid):
    if type(pid) is not int or pid<=0:return None
    base=Path("/proc")/str(pid)
    if base.stat().st_uid!=os.getuid() or os.readlink(base/"exe")!=EXECUTABLE:return None
    # /proc/pid/stat comm may contain spaces or parentheses; last ')' ends comm.
    fields=(base/"stat").read_text().rsplit(")",1)[1].split()
    return (pid,int(fields[19])) # field 22, birth clock ticks

def socket_identity():
    path=os.environ.get("SWAYSOCK","")
    if not path:return None
    st=os.stat(path)
    if not stat.S_ISSOCK(st.st_mode) or st.st_uid!=os.getuid():return None
    return (path,st.st_dev,st.st_ino)

class Native:
    def __init__(self):
        from gi.repository import Gio,GLib
        self.gio,self.glib=Gio,GLib
        self.bus=Gio.bus_get_sync(Gio.BusType.SESSION,None)
    def call(self,dest,path,interface,method,args,result):
        return self.bus.call_sync(dest,path,interface,method,args,
            self.glib.VariantType.new(result),self.gio.DBusCallFlags.NO_AUTO_START,
            350,None).unpack()[0]
    def owner(self,address,service):
        g=self.glib
        registered=self.call(WATCHER,"/StatusNotifierWatcher","org.freedesktop.DBus.Properties",
            "Get",g.Variant("(ss)",(WATCHER,"RegisteredStatusNotifierItems")),"(v)")
        if address not in registered:return None
        params=g.Variant("(s)",(service,))
        owner=self.call(BUS,"/org/freedesktop/DBus",BUS,"GetNameOwner",params,"(s)")
        if owner!=service:return None
        return self.call(BUS,"/org/freedesktop/DBus",BUS,"GetConnectionUnixProcessID",params,"(u)")
    process=staticmethod(process_identity)
    socket=staticmethod(socket_identity)
    def tree(self,sock):
        r=subprocess.run(["swaymsg","-s",sock[0],"-t","get_tree","-r"],capture_output=True,timeout=.5,check=True)
        if len(r.stdout)>8_000_000:raise ValueError("tree size")
        return json.loads(r.stdout)
    def focus(self,sock,id):
        # Exact selected mapped ID, not app name or a shell command.
        r=subprocess.run(["swaymsg","-s",sock[0],"-r",f"[con_id={id}] focus"],capture_output=True,timeout=.5)
        reply=json.loads(r.stdout)
        if r.returncode==0 and isinstance(reply,list) and len(reply)==1 and reply[0].get("success") is True:
            return FOCUSED
        # The command was dispatched; do not send a second activation if
        # acknowledgment is missing/ambiguous.
        return UNKNOWN

def route(address,service,path,native):
    if not unique_registration(address,service,path):return FALLBACK
    try:
        pid=native.owner(address,service)
        identity=native.process(pid)
        sock=native.socket()
        if not identity or not sock:return FALLBACK
        id=mapped_window(native.tree(sock),pid)
        if id is None:return FALLBACK
        # Revalidate generation, registration and compositor socket after tree read.
        if (native.owner(address,service)!=pid or native.process(pid)!=identity
                or native.socket()!=sock or mapped_window(native.tree(sock),pid)!=id
                or native.owner(address,service)!=pid or native.process(pid)!=identity or native.socket()!=sock):return FALLBACK
    except Exception:
        return FALLBACK
    try:
        return native.focus(sock,id)
    except Exception:
        return UNKNOWN

def main():
    if len(sys.argv)!=4 or not unique_registration(*sys.argv[1:]):return FALLBACK
    try:native=Native()
    except Exception:return FALLBACK
    return route(*sys.argv[1:],native)
if __name__=="__main__":
    sys.exit(main())
