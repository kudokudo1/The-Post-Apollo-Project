#!/usr/bin/env python3
"""Synthetic-only native receipt/file custody proof; never a notification server."""
import io
import os
import re
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

from gi.repository import Gio, GLib
from PIL import Image

NAME="org.postapollo.TestBrowserMedia"
PATH="/org/postapollo/TestBrowserMedia"
IFACE=NAME
METHOD="Deliver"
XML=f'<node><interface name="{IFACE}"><method name="{METHOD}"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="out"/></method></interface></node>'


def read_exact_png(parent_fd,directory,filename,expected_uid):
    # Only a private fixture resource directory and exact issued basename are
    # supplied by the trusted receipt owner; never by message body alone.
    if not re.fullmatch(r"receipt-[a-f0-9]{8}",directory) or filename!="image.png":
        return False
    dfd=fd=-1
    try:
        dfd=os.open(directory,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW,dir_fd=parent_fd)
        ds=os.fstat(dfd)
        if ds.st_uid!=expected_uid or stat.S_IMODE(ds.st_mode)!=0o700:
            return False
        fd=os.open(filename,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK,dir_fd=dfd)
        st=os.fstat(fd)
        if not stat.S_ISREG(st.st_mode) or st.st_uid!=expected_uid or st.st_nlink!=1 or not 0<st.st_size<=131072:
            return False
        raw=os.read(fd,131073)
        if len(raw)!=st.st_size:
            return False
        with Image.open(io.BytesIO(raw)) as im:
            if im.format!="PNG" or not (1<=im.width<=200 and 1<=im.height<=100):
                return False
            im.verify()
        with Image.open(io.BytesIO(raw)) as im:
            im.load()
        return True
    except (OSError,ValueError,Image.DecompressionBombError):
        return False
    finally:
        if fd>=0:os.close(fd)
        if dfd>=0:os.close(dfd)


def send_cases(kind):
    bus=Gio.bus_get_sync(Gio.BusType.SESSION,None)
    cases=[("event","receipt-deadbeef/image.png"),("event","receipt-deadbeef/../image.png"),
           ("event","https://example.invalid/image.png"),("other","receipt-deadbeef/image.png")]
    expected=["accepted","refused","refused","refused"] if kind=="trusted" else ["refused"]*4
    for pair,answer in zip(cases,expected):
        result=bus.call_sync(NAME,PATH,IFACE,METHOD,GLib.Variant("(ss)",pair),
             GLib.VariantType("(s)"),Gio.DBusCallFlags.NONE,4000,None)
        assert result.unpack()[0]==answer,(kind,pair,result.unpack())


def file_cases(root,safe,parent):
    # No symlink, no hard link, no traversal, no large or non-PNG data.
    symlink=root/"receipt-12345678";symlink.symlink_to(safe,target_is_directory=True)
    assert not read_exact_png(parent,symlink.name,"image.png",os.getuid())
    bad=root/"receipt-11223344";bad.mkdir(mode=0o700);(bad/"image.png").symlink_to(safe/"image.png")
    assert not read_exact_png(parent,bad.name,"image.png",os.getuid());(bad/"image.png").unlink()
    os.link(safe/"image.png",bad/"image.png")
    assert not read_exact_png(parent,bad.name,"image.png",os.getuid());(bad/"image.png").unlink()
    Image.new("RGB",(201,68)).save(bad/"image.png")
    assert not read_exact_png(parent,bad.name,"image.png",os.getuid())
    (bad/"image.png").write_bytes(b"x"*131073);assert not read_exact_png(parent,bad.name,"image.png",os.getuid())
    (bad/"image.png").write_bytes(b"not png");assert not read_exact_png(parent,bad.name,"image.png",os.getuid())
    assert not read_exact_png(parent,safe.name,"../image.png",os.getuid())
    assert not read_exact_png(parent,safe.name,"image.png",os.getuid()+1)

def run():
    assert os.environ.get("PA_SYNTHETIC_BROWSER_RECEIPT")=="PRIVATE_BUS_ONLY"
    bus=Gio.bus_get_sync(Gio.BusType.SESSION,None)
    assert bus.get_unique_name()
    with tempfile.TemporaryDirectory() as t:
        root=Path(t);safe=root/"receipt-deadbeef";safe.mkdir(mode=0o700)
        Image.new("RGB",(120,68),(24,180,90)).save(safe/"image.png")
        parent=os.open(root,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
        assert read_exact_png(parent,safe.name,"image.png",os.getuid())
        file_cases(root,safe,parent)
        node=Gio.DBusNodeInfo.new_for_xml(XML)
        loop=GLib.MainLoop();children=[];trusted_pid=None;seen=[]
        def credential(sender,method):
            return bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus",
                 method,GLib.Variant("(s)",(sender,)),GLib.VariantType("(u)"),
                 Gio.DBusCallFlags.NONE,3000,None).unpack()[0]
        def dispatch(conn,sender,path,interface,method,parameters,invocation):
            event,requested=parameters.unpack()
            pid=credential(sender,"GetConnectionUnixProcessID")
            uid=credential(sender,"GetConnectionUnixUser")
            # The fixture owner issued exact event/resource custody at child
            # launch. No field supplied by Deliver can turn into authority.
            allowed=(pid==trusted_pid and uid==os.getuid() and event=="event"
                and requested=="receipt-deadbeef/image.png"
                and read_exact_png(parent,safe.name,"image.png",uid))
            seen.append((pid,allowed))
            invocation.return_value(GLib.Variant("(s)",("accepted" if allowed else "refused",)))
        registered=bus.register_object(PATH,node.interfaces[0],dispatch,None,None)
        bus.call_sync("org.freedesktop.DBus","/org/freedesktop/DBus","org.freedesktop.DBus",
          "RequestName",GLib.Variant("(su)",(NAME,0)),GLib.VariantType("(u)"),Gio.DBusCallFlags.NONE,3000,None)
        trusted=subprocess.Popen([sys.executable,__file__,"trusted"])
        trusted_pid=trusted.pid;children.append(trusted)
        wrong=subprocess.Popen([sys.executable,__file__,"wrong"]);children.append(wrong)
        def poll():
            if all(p.poll() is not None for p in children):loop.quit();return False
            return True
        GLib.timeout_add(50,poll)
        GLib.timeout_add_seconds(10,lambda:loop.quit() or False)
        try:
            loop.run()
            assert all(p.poll()==0 for p in children),[p.poll() for p in children]
            assert len(seen)==8 and sum(ok for pid,ok in seen)==1
            assert {pid for pid,ok in seen}=={trusted.pid,wrong.pid}
        finally:
            for p in children:
                if p.poll() is None:p.kill();p.wait()
            bus.unregister_object(registered);os.close(parent)
    print("BROWSER_MEDIA_RECEIPT_PRIVATE_PASS exact native sender PID/UID, event/file scope and bounded PNG")

if __name__=="__main__":
    if sys.argv[1:]==["--file-only"]:
        assert os.environ.get("PA_SYNTHETIC_BROWSER_RECEIPT")=="PRIVATE_BUS_ONLY"
        with tempfile.TemporaryDirectory() as t:
            root=Path(t);safe=root/"receipt-deadbeef";safe.mkdir(mode=0o700)
            Image.new("RGB",(120,68),(24,180,90)).save(safe/"image.png")
            parent=os.open(root,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
            try:
                assert read_exact_png(parent,safe.name,"image.png",os.getuid())
                file_cases(root,safe,parent)
            finally:os.close(parent)
        print("BROWSER_MEDIA_RECEIPT_FILE_PASS")
    elif len(sys.argv)==2:
        assert os.environ.get("PA_SYNTHETIC_BROWSER_RECEIPT")=="PRIVATE_BUS_ONLY"
        send_cases(sys.argv[1])
    else:
        run()
