#!/usr/bin/python3
"""Confirmed Power action, ordered private app-owned checkpoint/end-session.

0 verified optional participants; 10 neither managed; 21 Kitty failure;
22 admitted Brave owner unavailable/unclean; 23 canceled or uncertain.
Never exits the computer, scans process tables, or signals arbitrary apps.
"""
from pathlib import Path
import os
import signal
import socket
import stat
import struct
import sys
import uuid

from kitty_pre_exit import checkpoint
from brave_session_owner import (trial,native_scope,runtime_path,exact_private,
                                 message,send,Refused,read_owner,verify_process,live_pidfd)

def brave_end(*,scope=native_scope,trial_adapter=trial,runtime=runtime_path):
    if os.environ.get("SWAYPX_TIMEW_XX_IDENTITY")!="1":
        return 10
    try:
        current=scope()
        if not current.get("count"):
            # No admitted native Brave identity; do not affect unmanaged apps.
            # An opted-in managed owner still starting or lacking receipts is
            # not a verified no-app state, so fail rather than silently bypass.
            root=runtime()
            if root.exists() or root.is_symlink():return 22
            return 10
        exe=trial_adapter()
        if exe is None:return 22
        root=runtime();exact_private(root,stat.S_ISDIR)
        endpoint=root/"owner.sock"
        before=exact_private(endpoint,stat.S_ISSOCK)
        record=read_owner(root)
        if (record["child_pid"]!=current.get("pid") or record["session"]!=current["session"]
                or record["child_exe"]!=str(exe)):
            return 22
        # No kill authority here. Verify the admitted exact child independently
        # and hold its pidfd across the owner request.
        child_fd=os.pidfd_open(record["child_pid"])
        try:
            verify_process(record["child_pid"],record["child_start"],exe,child_fd,record["child_inode"])
            result=request_owner(root,endpoint,before,record,current)
            return 22 if result==0 and live_pidfd(child_fd) else result
        finally:os.close(child_fd)

    except (OSError,ValueError,TypeError,KeyError,IndexError):
        return 22


def request_owner(root,endpoint,before,record,current):
    nonce=str(uuid.uuid4())
    with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as conn:
        conn.settimeout(25)
        conn.connect(str(endpoint))
        pid,uid,_=struct.unpack("3i",conn.getsockopt(socket.SOL_SOCKET,socket.SO_PEERCRED,12))
        # SO_PEERPIDFD (Linux UAPI socket option 77) binds the actual Unix peer.
        peer=struct.unpack("i",conn.getsockopt(socket.SOL_SOCKET,77,4))[0]
        try:
            after=exact_private(endpoint,stat.S_ISSOCK)
            if (uid!=os.geteuid() or pid!=record["owner_pid"] or not live_pidfd(peer)
                    or (before.st_dev,before.st_ino)!=(after.st_dev,after.st_ino)
                    or read_owner(root)!=record):
                return 22
            owner_exe=Path(record["owner_exe"])
            if owner_exe.stat().st_uid!=0 or owner_exe.stat().st_mode&0o022:return 22
            verify_process(pid,record["owner_start"],owner_exe,peer)
            send(conn,{"version":1,"action":"session-ending","nonce":nonce,
                       **{k:current[k] for k in ("session","digest","count")}})
            result=message(conn)
            expected={"version":1,"nonce":nonce,"status":"clean-child-exit",
                      **{k:current[k] for k in ("session","digest","count")}}
            return 0 if result==expected else 22
        finally:os.close(peer)


def coordinated(*,kitty=checkpoint,brave=brave_end):
    # Save terminal before an irreversible browser end-session. Any terminal
    # failure stops the sequence. The user must explicitly override the gate.
    k=kitty()
    if k not in (0,10):return 21
    b=brave()
    if b not in (0,10):return b
    return 10 if k==b==10 else 0


def main():
    if sys.argv[1:]:return 2
    # Cancel is immediate at this process boundary; closing the private
    # connection before dispatch refuses the owner action. After dispatch,
    # the browser may already be ending and cannot be resurrected here.
    def canceled(_sig,_frame):raise SystemExit(23)
    signal.signal(signal.SIGTERM,canceled)
    signal.signal(signal.SIGINT,canceled)
    return coordinated()


if __name__=="__main__":
    sys.exit(main())
