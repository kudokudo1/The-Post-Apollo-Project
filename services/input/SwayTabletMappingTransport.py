"""Private SwayPX mapping receipt/CAS transport.

Requires the dedicated compositor receipt extension. No fallback to generic
input commands. Not registered by any production launcher: the independent
guardian and physical-device qualification are required before activation.
"""
import json
import re
import secrets
import socket
import struct
import time
from TabletMappingGuardian import Output, Mapping, Device, Snapshot, valid_snapshot

HEADER=struct.Struct("=6sII")
MAGIC=b"i3-ipc"
GET_INPUTS=100
GET_OUTPUTS=3
RUN_COMMAND=0
MAX_FRAME=2*1024*1024

def _rect(raw):
    if not isinstance(raw,dict):raise ValueError("rect")
    return tuple(raw.get(k) for k in ("x","y","width","height"))

def parse_snapshot(inputs,outputs,identifier,session):
    if not isinstance(inputs,list) or not isinstance(outputs,list) or len(inputs)>512 or len(outputs)>64:
        raise ValueError("inventory bounds")
    matches=[d for d in inputs if isinstance(d,dict) and d.get("identifier")==identifier]
    if len(matches)!=1 or matches[0].get("type")!="tablet_tool":
        raise ValueError("device identity")
    d=matches[0];r=d.get("post_apollo_tablet_mapping")
    if not isinstance(r,dict):raise ValueError("mapping receipt unavailable")
    oo=[]
    for o in outputs:
        if not isinstance(o,dict):raise ValueError("output")
        if o.get("active") is not True:continue
        name=o.get("name");epoch=o.get("post_apollo_output_generation")
        if not isinstance(name,str) or not re.fullmatch(r"[A-Za-z0-9_.-]{1,128}",name) or type(epoch) is not int or epoch<=0:
            raise ValueError("output receipt unavailable")
        oo.append(Output(name,epoch,_rect(o.get("rect")),o.get("transform")))
    oo=tuple(sorted(oo,key=lambda o:o.name))
    mapping=Mapping(r.get("kind"),r.get("output",""),_rect(r["region"]) if "region" in r else None)
    matrix=(d.get("libinput") or {}).get("calibration_matrix")
    if matrix is not None and not isinstance(matrix,list):raise ValueError("matrix")
    for k in ("incarnation","generation"):
        if type(r.get(k)) is not int or r[k]<=0:raise ValueError("tablet receipt")
    result=Snapshot(session,oo,Device(identifier,r["incarnation"],r["generation"],mapping,None if matrix is None else tuple(matrix)))
    if not valid_snapshot(result):raise ValueError("effective snapshot unavailable")
    return result

def command(prior,mapping,matrix):
    # Sway commands parse quoted strings, comma/semicolon and criteria.
    # Reject unsafe identifiers instead of guessing escape semantics.
    identifier=prior.device.identifier
    if not isinstance(identifier,str) or not re.fullmatch(r"[A-Za-z0-9_ .:+()-]{1,200}",identifier) or identifier=="*" or identifier.startswith("type:"):
        raise ValueError("identifier not admitted")
    if mapping.kind=="output":
        target=next(o for o in prior.outputs if o.name==mapping.output);coords=""
    elif mapping.kind=="region":
        x,y,w,h=mapping.region
        matching=[o for o in prior.outputs if x>=o.rect[0] and y>=o.rect[1] and x+w<=o.rect[0]+o.rect[2] and y+h<=o.rect[1]+o.rect[3]]
        if len(matching)!=1:raise ValueError("ambiguous region output")
        target=matching[0];coords=" "+ " ".join(str(n) for n in mapping.region)
    else:raise ValueError("mapping")
    values="" if matrix is None else " "+" ".join(format(n,".9g") for n in matrix)
    return f'input "{identifier}" post_apollo_tablet_map {prior.device.incarnation} {prior.device.generation} {mapping.kind} {target.name} {target.generation}{coords}{values}'

class Transport:
    def __init__(self,channel:socket.socket,clock=time.monotonic):
        # A single already-connected, owner-provided private IPC channel.
        # This class never opens SWAYSOCK or reconnects.
        self.channel=channel;self.session=secrets.token_hex(16);self.clock=clock
    def _exact(self,n,deadline):
        out=bytearray()
        while len(out)<n:
            left=deadline-self.clock()
            if left<=0:raise TimeoutError()
            self.channel.settimeout(left)
            chunk=self.channel.recv(n-len(out))
            if not chunk:raise OSError("disconnected")
            out.extend(chunk)
        return out
    def _call(self,kind,payload,deadline):
        raw=payload.encode("utf-8")
        remaining=deadline-self.clock()
        if remaining<=0:raise TimeoutError()
        self.channel.settimeout(remaining);self.channel.sendall(HEADER.pack(MAGIC,len(raw),kind)+raw)
        magic,length,result_kind=HEADER.unpack(self._exact(HEADER.size,deadline))
        if magic!=MAGIC or result_kind!=kind or not 0<length<=MAX_FRAME:raise ValueError("invalid IPC frame")
        return json.loads(self._exact(length,deadline))
    def read(self,identifier,deadline):
        # Bracket exact device with output snapshots; reject a changed layout.
        outputs=self._call(GET_OUTPUTS,"",deadline)
        inputs=self._call(GET_INPUTS,"",deadline)
        after=self._call(GET_OUTPUTS,"",deadline)
        a=parse_snapshot(inputs,outputs,identifier,self.session)
        b=parse_snapshot(inputs,after,identifier,self.session)
        if a!=b:raise ValueError("output changed")
        return a
    def apply(self,prior,mapping,matrix,deadline):
        if prior.session!=self.session:raise ValueError("session mismatch")
        msg=command(prior,mapping,matrix)
        reply=self._call(RUN_COMMAND,msg,deadline)
        if not isinstance(reply,list) or len(reply)!=1 or not isinstance(reply[0],dict) or type(reply[0].get("success")) is not bool:
            raise ValueError("unknown command outcome")
        if not reply[0]["success"]:return None
        return self.read(prior.device.identifier,deadline)
