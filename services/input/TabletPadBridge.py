"""One explicit private SwayPX pad profile session. No shell or raw event stream."""
import json
import os
import select
import socket
import struct
import sys

HEADER=struct.Struct("=6sII");MAGIC=b"i3-ipc";INPUTS=100;PROFILE=102;ACTION=(1<<31)|22
ACTIONS=frozenset(("todo","social","finance","notifications","apolloHub","clock","weatherStation","media","git","hospital"))
MAX_FRAME=2*1024*1024
def emit(**value):print(json.dumps(value,separators=(",",":"),allow_nan=False),flush=True)
def exact(sock,n):
    data=bytearray()
    while len(data)<n:
        part=sock.recv(n-len(data))
        if not part:raise EOFError()
        data.extend(part)
    return data
def read(sock):
    magic,length,kind=HEADER.unpack(exact(sock,HEADER.size))
    if magic!=MAGIC or not 0<length<=MAX_FRAME:raise ValueError("frame")
    return kind,json.loads(exact(sock,length))
def send(sock,kind,payload=None):
    raw=b"" if payload is None else json.dumps(payload,separators=(",",":"),allow_nan=False).encode()
    if len(raw)>16384:raise ValueError("profile bounds")
    sock.sendall(HEADER.pack(MAGIC,len(raw),kind)+raw)
def inventory(raw):
    if not isinstance(raw,list) or len(raw)>512:raise ValueError("inventory")
    result=[]
    for d in raw:
        if not isinstance(d,dict) or d.get("type")!="tablet_pad":continue
        p=d.get("post_apollo_pad_controls")
        if not isinstance(p,dict):continue
        ident=d.get("identifier");inc=p.get("incarnation");groups=p.get("groups")
        if not isinstance(ident,str) or not 0<len(ident)<=200 or type(inc) is not int or not 0<inc<2**53 or not isinstance(groups,list) or len(groups)>16:continue
        clean=[]
        for g in groups:
            if not isinstance(g,dict) or type(g.get("id")) is not int or not 0<=g["id"]<16 or type(g.get("modes")) is not int or not 1<=g["modes"]<=16:continue
            controls={}
            for kind,limit in (("buttons",64),("rings",16),("strips",16)):
                values=g.get(kind)
                if not isinstance(values,list) or len(values)>limit or not all(type(v) is int and 0<=v<limit for v in values):break
                controls[kind]=sorted(set(values))
            if len(controls)==3:clean.append({"id":g["id"],"modes":g["modes"],**controls})
        result.append({"identifier":ident,"name":str(d.get("name","Tablet pad"))[:128],"incarnation":inc,"groups":clean})
    return result
def valid_bindings(rows,devices):
    if not isinstance(rows,list) or not 0<len(rows)<=64:return False
    seen=set()
    for b in rows:
        if not isinstance(b,dict) or set(b)!={"device","incarnation","group","mode","kind","index","direction","action"}:return False
        if b["action"] not in ACTIONS or b["kind"] not in ("button","ring","strip") or any(type(b[k]) is not int for k in ("incarnation","group","mode","index","direction")):return False
        if b["direction"] not in ((0,) if b["kind"]=="button" else (-1,1)):return False
        matches=[d for d in devices if d["identifier"]==b["device"] and d["incarnation"]==b["incarnation"]]
        if len(matches)!=1:return False
        groups=[g for g in matches[0]["groups"] if g["id"]==b["group"]]
        if len(groups)!=1 or not 0<=b["mode"]<groups[0]["modes"] or b["index"] not in groups[0][b["kind"]+"s"]:return False
        key=tuple(b[k] for k in ("device","incarnation","group","mode","kind","index","direction"))
        if key in seen:return False
        seen.add(key)
    return True
def main():
    with socket.socket(socket.AF_UNIX,socket.SOCK_STREAM) as sock:
        sock.settimeout(2);sock.connect(os.environ["SWAYSOCK"]);send(sock,INPUTS)
        kind,raw=read(sock)
        if kind!=INPUTS:raise ValueError("inventory kind")
        devices=inventory(raw)
        emit(event="inventory",devices=devices)
        pending=None;generation=0;sequence=0;buf=bytearray()
        while True:
            ready,_,_=select.select([0,sock],[],[])
            if 0 in ready:
                chunk=os.read(0,4096)
                if not chunk:return
                buf.extend(chunk)
                if len(buf)>32768:raise ValueError("command bounds")
                while b"\n" in buf:
                    rawline,_,rest=buf.partition(b"\n");buf=bytearray(rest)
                    command=json.loads(rawline)
                    if pending or not isinstance(command,dict):raise ValueError("overlap")
                    if command.get("op")=="arm" and set(command)=={"op","bindings"} and valid_bindings(command["bindings"],devices):
                        pending="arm";send(sock,PROFILE,command)
                    elif command=={"op":"disarm"} and generation:
                        generation=0;pending="disarm";send(sock,PROFILE,command)
                    else:emit(event="refused")
            if sock in ready:
                kind,msg=read(sock)
                if not isinstance(msg,dict):raise ValueError("reply")
                if kind==PROFILE and pending:
                    if msg.get("success") is True:
                        if pending=="arm":
                            g=msg.get("generation")
                            if type(g) is not int or not 0<g<2**53:raise ValueError("generation")
                            generation=g;sequence=0;emit(event="armed",generation=g)
                        else:emit(event="disarmed");return
                    else:emit(event="refused")
                    pending=None
                elif kind==ACTION and generation and not pending:
                    g=msg.get("generation");q=msg.get("sequence");a=msg.get("action")
                    if msg.get("version")!=1 or g!=generation or type(q) is not int or q!=sequence+1:raise ValueError("sequence")
                    sequence=q
                    if a=="revoked":emit(event="revoked");return
                    if a not in ACTIONS:raise ValueError("action")
                    emit(event="action",action=a,generation=g,sequence=q)
                elif kind!=ACTION:raise ValueError("unexpected reply")
if __name__=="__main__":
    try:main()
    except (OSError,ValueError,TypeError,EOFError,KeyError,OverflowError):emit(event="unavailable")
