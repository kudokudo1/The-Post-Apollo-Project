#!/usr/bin/env python3
"""Disposable Unix IPC peer: real framing, synthetic compositor only."""
import json
import re
import socket
import struct
import sys
from pathlib import Path

HEADER=struct.Struct("=6sII")
path=Path(sys.argv[1])
mode=sys.argv[2]
host=dict(x=120,y=110,width=1000,height=700)
guest=dict(x=231,y=111,width=888,height=698)
token=None
version=None
moves=0
status_v2=0
clears=[]
pair_versions=[]
def recv(conn,n):
    result=b""
    while len(result)<n:
        data=conn.recv(n-len(result))
        if not data:
            if not result: return None
            raise RuntimeError("truncated frame")
        result+=data
    return result
def reply(ok,error=None):
    return [dict(success=ok,**({"error":error} if error else {}))]
def tree():
    return dict(type="root",nodes=[
        dict(id=81,name="QS_SOCIAL_MENU",visible=True,shell="xdg_shell",rect=host),
        dict(id=92,name="Discord",app_id="vesktop",visible=True,shell="xdg_shell",rect=guest)])
with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as server:
    server.bind(str(path))
    server.listen(1)
    server.settimeout(20)
    conn,_=server.accept()
    with conn:
        conn.settimeout(15)
        while True:
            raw=recv(conn,HEADER.size)
            if raw is None: break
            magic,n,typ=HEADER.unpack(raw)
            assert magic==b"i3-ipc" and n<65536
            payload=recv(conn,n).decode() if n else ""
            if typ==4:
                result=tree()
            elif typ==0:
                if payload.startswith("stage_director_social supports "):
                    assert payload.split()[-1] in ("legacy-owner-v1","header-owner-v2")
                    result=reply(True)
                elif payload=="stage_director_social status":
                    result=reply(token is not None,"Stage Director Social has no current native pair" if token is None else None)
                elif payload.startswith("stage_director_social ") and "_owned_v" in payload:
                    _,op,h,g,rail,inset,top,t=payload.split()
                    v=int(op[-1])
                    assert (h,g,rail,inset,top)==("81","92","110","1","0" if v==1 else "56")
                    assert re.fullmatch("[0-9a-f]{32}",t)
                    if op.startswith("pair_"):
                        assert token is None
                        assert guest["y"]==111+int(top)
                        token=t;version=v;pair_versions.append(v)
                        result=reply(True)
                    elif op.startswith("status_"):
                        if v==2:
                            status_v2+=1
                            # Admission uses two status reads. Drop after a
                            # renewal has succeeded, so QML sees actual V2.
                            if mode=="loss" and status_v2==5:
                                break
                        result=reply(t==token and v==version)
                    elif op.startswith("clear_"):
                        assert t==token and v==version
                        clears.append(v);token=None;version=None
                        result=reply(True)
                    else: raise AssertionError("unknown owned op")
                else:
                    assert token is None
                    m=re.fullmatch(r'\[con_id="92"\] resize set width (\d+) px height (\d+) px; \[con_id="92"\] move absolute position (-?\d+) px (-?\d+) px',payload)
                    assert m,"unexpected mutation"
                    w,h,x,y=map(int,m.groups())
                    guest=dict(x=x,y=y,width=w,height=h)
                    moves+=1
                    result=reply(True)+reply(True)
            else: raise AssertionError("unexpected IPC type")
            data=json.dumps(result,separators=(",",":")).encode()
            conn.sendall(HEADER.pack(b"i3-ipc",len(data),typ)+data)
if mode=="roundtrip":
    assert pair_versions==[1,2,1] and clears==[1,2,1] and token is None and moves==2 and guest["y"]==111
    assert status_v2>=6
else:
    assert pair_versions==[1,2] and clears==[1] and token is not None and moves==1 and guest["y"]==167
print("SOCIAL_OWNER_WIRE_PASS "+mode,flush=True)
