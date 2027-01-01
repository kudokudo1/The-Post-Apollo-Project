#!/usr/bin/python3
"""Explicit Brave 1.94.121 native XX trial owner; never adopts a browser.

Only the child actually launched by this opt-in owner can receive Chromium's
POSIX SessionEnding SIGTERM. A successful response requires its real exit
status zero, not just pidfd retirement. No browser data or arbitrary argv.
"""
from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import re
import select
import signal
import socket
import stat
import struct
import subprocess
import sys
import time
import uuid

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "services/time"))
from MachineSameSessionWindowIdentity import _session_socket, IdentityError

OWNER="post-apollo-brave-session-ending-v1"
APP="brave-browser"
VERSION=re.compile(rb"Brave Browser 152\.1\.94\.121(?: [^\r\n]+)?\n?\Z")
ID=re.compile(r"[0-9a-f]{32}\Z")
DIGEST=re.compile(r"[0-9a-f]{64}\Z")
HEADER=struct.Struct("=6sII")
MAX_TREE=8*1024*1024
MAX_NODES=4096
MAX_WINDOWS=128
END_TIMEOUT=20


class Refused(ValueError):
    pass


def exact_private(node,kind):
    st=node.lstat()
    if st.st_uid!=os.geteuid() or st.st_mode&0o077 or not kind(st.st_mode):
        raise Refused("PRIVATE OWNER REQUIRED")
    return st


def trial():
    if os.environ.get("SWAYPX_TIMEW_XX_IDENTITY")!="1":
        return None
    exe=Path(os.environ.get("SWAYPX_TIMEW_XX_CLIENT_EXE",""))
    if (not exe.is_absolute() or exe.resolve(strict=True)!=exe
            or os.environ.get("SWAYPX_TIMEW_XX_APP_ID")!=APP):
        raise Refused("EXACT TRIAL SCOPE REQUIRED")
    st=exe.stat()
    if not stat.S_ISREG(st.st_mode) or st.st_uid!=0 or st.st_mode&0o022:
        raise Refused("TRUSTED INSTALLED BROWSER REQUIRED")
    state=Path(os.environ.get("SWAYPX_TIMEW_XX_STATE_DIR",""))
    if not state.is_absolute() or state==Path("/"):
        raise Refused("EXPLICIT NATIVE TRIAL OWNER REQUIRED")
    exact_private(state,stat.S_ISDIR)
    return exe


def version_check(exe):
    result=subprocess.run([str(exe),"--version"],capture_output=True,check=True,timeout=5)
    if not VERSION.fullmatch(result.stdout):
        raise Refused("EXACT QUALIFIED BRAVE VERSION REQUIRED")


def scoped_windows(tree):
    # Native get_tree transport is already used by TimeW. Project only
    # admitted app/pid/shell/opaque receipt; never access titles, URLs,
    # profile data, argv or other ambient fields, never retain the tree.
    nodes=0
    windows=[]
    def walk(node,depth=0):
        nonlocal nodes
        nodes+=1
        if nodes>MAX_NODES or depth>48 or not isinstance(node,dict):
            raise Refused("INVALID COMPOSITOR WINDOW INVENTORY")
        if node.get("app_id")==APP and node.get("shell")=="xdg_shell":
            windows.append((node.get("pid"),node.get("post_apollo_durable_window_identity")))
            if len(windows)>MAX_WINDOWS:raise Refused("WINDOW SCOPE TOO LARGE")
        for name in ("nodes","floating_nodes"):
            children=node.get(name,[])
            if not isinstance(children,list):raise Refused("INVALID COMPOSITOR INVENTORY")
            for c in children:walk(c,depth+1)
    walk(tree)
    return windows


def native_scope():
    # Actual current Sway socket is authenticated by the existing TimeW
    # peer UID/PID/start/socket identity owner. Read only, one fixed request.
    channel,session=_session_socket()
    with channel:
        channel.sendall(HEADER.pack(b"i3-ipc",0,4))
        def take(n):
            out=bytearray()
            while len(out)<n:
                value=channel.recv(n-len(out))
                if not value:raise Refused("NATIVE INVENTORY LOST")
                out.extend(value)
            return bytes(out)
        magic,length,kind=HEADER.unpack(take(HEADER.size))
        if magic!=b"i3-ipc" or kind!=4 or not 1<=length<=MAX_TREE:
            raise Refused("INVALID NATIVE INVENTORY")
        rows=scoped_windows(json.loads(take(length)))
    admitted=[(p,i) for p,i in rows if i is not None]
    if not admitted:return {"session":session,"count":0,"app_count":len(rows)}
    if (len(admitted)!=len(rows) or any(type(p) is not int or p<=1 or
            not isinstance(i,str) or not ID.fullmatch(i) for p,i in admitted)
            or len({i for _,i in admitted})!=len(admitted)
            or len({p for p,_ in admitted})!=1):
        raise Refused("MIXED OR AMBIGUOUS NATIVE BROWSER SCOPE")
    pid=admitted[0][0]
    digest=hashlib.sha256(json.dumps([session,pid,sorted(i for _,i in admitted)],
                                   separators=(",",":")).encode()).hexdigest()
    return {"session":session,"pid":pid,"count":len(admitted),
            "app_count":len(rows),"digest":digest}


def proc_start(pid):
    raw=Path(f"/proc/{pid}/stat").read_bytes()
    fields=raw[raw.rfind(b")")+1:].split()
    start=int(fields[19])
    if start<=0:raise Refused("INVALID PROCESS LIFETIME")
    return start


def live_pidfd(fd):
    poller=select.poll()
    poller.register(fd,select.POLLIN)
    return not poller.poll(0)


def verify_process(pid,start,exe,fd,expected_inode=None):
    if not live_pidfd(fd) or proc_start(pid)!=start:
        raise Refused("BROWSER PROCESS LIFETIME CHANGED")
    proc=Path(f"/proc/{pid}")
    binary=proc/"exe"
    actual=binary.stat()
    expected=exe.stat()
    if (proc.stat().st_uid!=os.geteuid() or binary.resolve(strict=True)!=exe
            or (actual.st_dev,actual.st_ino)!=(expected.st_dev,expected.st_ino)
            or (expected_inode is not None and (actual.st_dev,actual.st_ino)!=tuple(expected_inode))
            or not live_pidfd(fd) or proc_start(pid)!=start):
        raise Refused("BROWSER PROCESS IDENTITY CHANGED")


def message(conn):
    data=bytearray()
    while len(data)<4096:
        b=conn.recv(4096-len(data))
        if not b:raise Refused("OWNER REQUEST LOST")
        data.extend(b)
        if b"\n" in data:
            if not data.endswith(b"\n") or data.count(b"\n")!=1:
                raise Refused("INVALID OWNER MESSAGE")
            return json.loads(data)
    raise Refused("OWNER REQUEST TOO LARGE")


def send(conn,value):
    conn.sendall(json.dumps(value,sort_keys=True,separators=(",",":")).encode()+b"\n")


def canonical_nonce(value):
    try:return isinstance(value,str) and str(uuid.UUID(value))==value
    except (ValueError,TypeError,AttributeError):return False


def connected(conn):
    p=select.poll();p.register(conn,select.POLLHUP|select.POLLERR|select.POLLNVAL)
    if p.poll(0):return False
    try:return conn.recv(1,socket.MSG_PEEK|socket.MSG_DONTWAIT)!=b""
    except BlockingIOError:return True


class SessionEnd:
    def __init__(self,child,exe,*,session,scope=native_scope,identity=verify_process):
        self.child=child
        self.exe=exe
        self.scope=scope
        self.session=session
        st=exe.stat();self.exe_inode=(st.st_dev,st.st_ino)
        self.identity=identity
        self.pidfd=os.pidfd_open(child.pid)
        self.start=proc_start(child.pid)
        self.attempted=False

    def close(self):
        os.close(self.pidfd)

    def end(self,request,*,still_requested=lambda:True):
        nonce=request.get("nonce") if isinstance(request,dict) else None
        failure={"version":1,"nonce":nonce,"status":"refused"}
        if (not isinstance(request,dict) or set(request)!={"version","action","nonce","session","digest","count"}
                or request["version"]!=1 or request["action"]!="session-ending"
                or not canonical_nonce(nonce) or not isinstance(request["session"],str)
                or not DIGEST.fullmatch(request["session"]) or not isinstance(request["digest"],str)
                or not DIGEST.fullmatch(request["digest"]) or type(request["count"]) is not int
                or not 1<=request["count"]<=MAX_WINDOWS or self.attempted):
            return failure
        try:
            current=self.scope()
            if (current.get("pid")!=self.child.pid or current.get("session")!=self.session or
                any(current.get(k)!=request[k] for k in ("session","digest","count"))):
                return failure
            self.identity(self.child.pid,self.start,self.exe,self.pidfd,self.exe_inode)
            if not still_requested():return dict(failure,status="canceled")
            # Irreversible once dispatched; never send again, even when the
            # caller disconnects, timeout occurs, or receipt is uncertain.
            self.attempted=True
            signal.pidfd_send_signal(self.pidfd,signal.SIGTERM)
            rc=self.child.wait(timeout=END_TIMEOUT)
            if rc!=0:return dict(failure,status="unclean")
            # Exact child owns rc0. This does not claim post-exit durable
            # compositor readback (native API exposes only mapped receipts).
            return {"version":1,"nonce":nonce,"status":"clean-child-exit",
                    "session":current["session"],"digest":current["digest"],
                    "count":current["count"]}
        except subprocess.TimeoutExpired:return dict(failure,status="uncertain")
        except (OSError,ValueError,TypeError,KeyError,IdentityError):
            return dict(failure,status="uncertain") if self.attempted else failure


def runtime_path():
    raw=os.environ.get("XDG_RUNTIME_DIR","")
    base=Path(raw)
    if not raw or not base.is_absolute() or base==Path("/"):
        raise Refused("PRIVATE RUNTIME REQUIRED")
    exact_private(base,stat.S_ISDIR)
    return base/OWNER


def inode(st):
    return [st.st_dev,st.st_ino]


def read_owner(runtime):
    path=runtime/"owner-v1.json"
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_CLOEXEC)
    with os.fdopen(fd,"rb") as f:
        st=os.fstat(f.fileno())
        if st.st_uid!=os.geteuid() or st.st_mode&0o077 or not stat.S_ISREG(st.st_mode) or not 0<st.st_size<=8192:
            raise Refused("INVALID PRIVATE OWNER RECEIPT")
        record=json.loads(f.read(8193))
    if (set(record)!={"version","owner_pid","owner_start","owner_exe","child_pid","child_start",
                      "child_exe","child_inode","session","directory","socket"}
            or record["version"]!=1 or inode(exact_private(runtime,stat.S_ISDIR))!=record["directory"]
            or inode(exact_private(runtime/"owner.sock",stat.S_ISSOCK))!=record["socket"]
            or type(record["owner_pid"]) is not int or record["owner_pid"]<=1
            or type(record["child_pid"]) is not int or record["child_pid"]<=1
            or type(record["owner_start"]) is not int or type(record["child_start"]) is not int):
        raise Refused("INVALID PRIVATE OWNER RECEIPT")
    return record


def publish_owner(runtime,endpoint,owner):
    record={"version":1,"owner_pid":os.getpid(),"owner_start":proc_start(os.getpid()),
            "owner_exe":str(Path("/proc/self/exe").resolve(strict=True)),
            "child_pid":owner.child.pid,"child_start":owner.start,
            "child_exe":str(owner.exe),"child_inode":list(owner.exe_inode),"session":owner.session,
            "directory":inode(exact_private(runtime,stat.S_ISDIR)),
            "socket":inode(exact_private(endpoint,stat.S_ISSOCK))}
    fd=os.open(runtime/"owner-v1.json",os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600)
    with os.fdopen(fd,"wb") as f:f.write(json.dumps(record).encode())
    return record


def launch():
    exe=trial()
    if exe is None:raise Refused("EXPLICIT TRIAL NOT ENABLED")
    version_check(exe)
    before=native_scope()
    if before["app_count"]:
        raise Refused("EXISTING BROWSER IS NOT ADOPTED")
    runtime=runtime_path()
    # An existing, unknown or stale owner is never overwritten.
    runtime.mkdir(mode=0o700)
    srv=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM)
    endpoint=runtime/"owner.sock"
    child=None;owner=None;record=None;socket_inode=None;directory_inode=inode(exact_private(runtime,stat.S_ISDIR))
    try:
        srv.bind(str(endpoint));os.chmod(endpoint,0o600);socket_inode=inode(exact_private(endpoint,stat.S_ISSOCK));srv.listen(2);srv.settimeout(.25)
        # Fixed normal-profile launch. Do not read profile lock, command line,
        # cookies, sessions or tabs. A Chromium single-instance handoff exits
        # this child; it never admits the unrelated existing browser.
        child=subprocess.Popen([str(exe),"--ozone-platform=wayland",
                                "--enable-features=WaylandSessionManagement","--restore-last-session"],
                               stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        owner=SessionEnd(child,exe,session=before["session"])
        record=publish_owner(runtime,endpoint,owner)
        while child.poll() is None:
            try:conn,_=srv.accept()
            except TimeoutError:continue
            with conn:
                conn.settimeout(3)
                try:
                    _,uid,_=struct.unpack("3i",conn.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12))
                    if uid!=os.geteuid():continue
                    reply=owner.end(message(conn),still_requested=lambda:connected(conn))
                    send(conn,reply)
                except (OSError,ValueError,TypeError):continue
        return child.returncode
    finally:
        if owner:owner.close()
        srv.close()
        # Only exact socket and directory we created; never terminate or
        # adopt a browser on owner failure. Unknown leftovers remain visible.
        try:
            if inode(exact_private(runtime,stat.S_ISDIR))!=directory_inode or inode(exact_private(endpoint,stat.S_ISSOCK))!=socket_inode:
                raise Refused("OWNER PATH CHANGED")
            receipt=runtime/"owner-v1.json"
            if record is not None:
                if read_owner(runtime)!=record:raise Refused("OWNER RECEIPT CHANGED")
                receipt.unlink()
            endpoint.unlink();runtime.rmdir()
        except (OSError,ValueError):pass


def main():
    if sys.argv[1:]!=["launch"]:
        return 2
    try:return launch()
    except (OSError,ValueError,TypeError,KeyError,IndexError,subprocess.SubprocessError):
        print("BRAVE SESSION OWNER UNAVAILABLE // NO ADOPTION",file=sys.stderr)
        return 1


if __name__=="__main__":
    sys.exit(main())
