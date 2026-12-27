"""An exact, optional dual-mono input matrix for the existing PATCH IN receipt."""
from contextlib import ExitStack
import json
import math
import os
import re
import subprocess
import time
from uuid import uuid4

from media_deck_patch import CHANNELS, ports, props
from px6_speaker_mix import SpeakerMix, node, signature
from px6_fx1_reverb import reachable

TAG = "post-apollo.px6.patch-in"
NODE = "PipeWire:Interface:Node"
LINK = "PipeWire:Interface:Link"


def normalized_balance(value):
    if type(value) not in (int, float) or not math.isfinite(value) or not -1 <= value <= 1:
        raise ValueError("SPLIT BALANCE MUST BE -1 TO 1")
    return float(value)


def gains(balance):
    balance = normalized_balance(balance)
    return {"Gain 1": (1-balance)/2, "Gain 2": (1+balance)/2}


def config(prefix, balance=0):
    no_auto = {"node.autoconnect":False,"node.dont-fallback":True,"node.dont-reconnect":True}
    return {"filter.graph":{"nodes":[
        {"type":"builtin","name":"tip","label":"copy"},
        {"type":"builtin","name":"ring","label":"copy"},
        {"type":"builtin","name":"sumL","label":"mixer","control":gains(balance)},
        {"type":"builtin","name":"sumR","label":"mixer","control":gains(balance)}],
        "links":[{"output":source+":Out","input":target+":In "+str(i+1)}
                 for i,source in enumerate(("tip","ring")) for target in ("sumL","sumR")],
        "inputs":["tip:In","ring:In"],"outputs":["sumL:Out","sumR:Out"]},
        "capture.props":{"node.name":prefix+"input","media.class":"Audio/Sink","node.virtual":True,
                         "priority.session":0,"audio.channels":2,"audio.position":["FL","FR"],**no_auto},
        "playback.props":{"node.name":prefix+"output","audio.channels":2,"audio.position":["FL","FR"],**no_auto}}


def prefix(token):
    if not isinstance(token,str) or not re.fullmatch(r"[a-f0-9]{32}",token):
        raise ValueError("INVALID SPLIT RECEIPT")
    private = os.environ.get("PA_PATCHBAY_PRIVATE") == "1"
    return ("pa-patch-fixture-px6-" if private else "post-apollo-px6-")+"split-"+token+"-"


def controls(capture):
    expected={f"sum{side}:Gain {i}" for side in ("L","R") for i in (1,2)}
    found={}
    for item in capture.get("info",{}).get("params",{}).get("Props",[]):
        raw=item.get("params",[])
        if not isinstance(raw,list) or len(raw)%2:
            continue
        for key,value in zip(raw[::2],raw[1::2]):
            if key not in expected:continue
            if key in found or type(value) not in (int,float) or not math.isfinite(value):
                raise ValueError("INVALID SPLIT CONTROL READBACK")
            found[key]=value
    if set(found)!=expected:
        raise ValueError("MISSING SPLIT BALANCE CONTROLS")
    left,right=found["sumL:Gain 1"],found["sumL:Gain 2"]
    if not all(0<=v<=1 for v in found.values()) or abs(left+right-1)>1e-5 or abs(left-found["sumR:Gain 1"])>1e-5 or abs(right-found["sumR:Gain 2"])>1e-5:
        raise ValueError("SPLIT MATRIX NO LONGER CENTERED")
    return normalized_balance(right-left)


def split_plan(entries, route, token, pid=None):
    name=prefix(token)
    capture=node(entries,name+"input","Audio/Sink")
    output=node(entries,name+"output","Stream/Output/Audio")
    client_id=props(capture).get("client.id")
    if client_id is None or client_id!=props(output).get("client.id"):
        raise ValueError("SPLIT CLIENT CHANGED")
    clients=[x for x in entries if x.get("type")=="PipeWire:Interface:Client" and x["id"]==client_id]
    if len(clients)!=1 or (pid is not None and str(props(clients[0]).get("pipewire.sec.pid"))!=str(pid)):
        raise ValueError("SPLIT CLIENT NOT OWNED")
    if reachable(entries,route.target,route.source) or reachable(entries,route.target,capture["id"]) or reachable(entries,capture["id"],route.source):
        raise ValueError("SPLIT FEEDBACK")
    src=ports(entries,route.source,"out",monitor=True)
    dest=ports(entries,route.target,"in")
    ci=ports(entries,capture["id"],"in")
    co=ports(entries,output["id"],"out")
    # Output path first so an AUX producer sees a complete downstream
    # route by the time its two input links appear.
    steps=[(output["id"],co[ch],route.target,dest[ch]) for ch in CHANNELS]+[
        (route.source,src[ch],capture["id"],ci[ch]) for ch in CHANNELS]
    pins=tuple(sorted((x["id"],props(x).get("object.serial")) for x in entries
        if x.get("type")=="PipeWire:Interface:Port" and x["id"] in {p for _,a,_,b in steps for p in (a,b)}))
    if len(pins)!=8 or any(s is None for _,s in pins):
        raise ValueError("SPLIT PORT IDENTITY LOST")
    edges=[x for x in entries if x.get("type")==LINK and x.get("info") and
           (x["info"].get("input-node-id") in (route.target,capture["id"]) or
            x["info"].get("output-node-id") in (capture["id"],output["id"]))]
    return capture,(signature(capture),signature(output),signature(clients[0]),pins),steps,edges


def exact_split(entries, route, token, pid=None):
    capture,pins,steps,edges=split_plan(entries,route,token,pid)
    desired={(a,b) for _,a,_,b in steps}
    actual={(e["info"]["output-port-id"],e["info"]["input-port-id"]) for e in edges}
    if actual!=desired or len(edges)!=len(desired) or any(props(e).get(TAG)!=token for e in edges):
        raise ValueError("SPLIT LINKS NOT EXACT")
    return capture,pins,controls(capture)


class SplitMatrix:
    """One route-bound native matrix. Its client owns all four links."""
    def __init__(self,read_graph,port,epoch,expected_speaker=None,balance=0):
        self.read_graph=read_graph;self.port=port;self.epoch=epoch;self.expected=expected_speaker
        self.balance=normalized_balance(balance);self.token=uuid4().hex
        self.stack=ExitStack();self.process=None;self.route=None;self.pins=None

    def _route(self,entries):
        from px6_patch_input import plan
        return plan(entries,self.port,self.epoch,self.expected,"stereo")

    def _emit(self,command):
        if self.process is None or self.process.poll() is not None:raise ValueError("SPLIT WORKER LOST")
        self.process.stdin.write(command+"\n");self.process.stdin.flush()

    def __enter__(self):
        try:
            entries=self.read_graph();self.route=self._route(entries)
            if any(x.get("type")==LINK and x.get("info",{}).get("input-node-id")==self.route.target for x in entries):
                raise ValueError("PATCH IN ALREADY HAS A SOURCE")
            self.process=subprocess.Popen(["/usr/bin/pw-cli"],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,text=True)
            self.stack.callback(SpeakerMix._stop,self.process)
            self._emit("load-module libpipewire-module-filter-chain "+json.dumps(config(prefix(self.token),self.balance),separators=(",",":")))
            deadline=time.monotonic()+2
            while True:
                try:
                    _,self.pins,steps,edges=split_plan(self.read_graph(),self.route,self.token,self.process.pid);break
                except (RuntimeError,ValueError) as err:
                    if isinstance(err,ValueError) and str(err)!="both independent stereo ports are required":raise
                    if self.process.poll() is not None or time.monotonic()>=deadline:raise
                    time.sleep(.025)
            if edges:raise ValueError("SPLIT ALREADY HAS FOREIGN LINK")
            self._emit("\n".join("create-link "+" ".join(map(str,step))+f" {{ object.linger=false {TAG}={self.token} }}" for step in steps))
            deadline=time.monotonic()+1.5
            while True:
                try:self.validate();break
                except ValueError as err:
                    if str(err)!="SPLIT LINKS NOT EXACT" or time.monotonic()>=deadline:raise
                    time.sleep(.025)
            return self
        except BaseException:
            self.stack.close();raise

    def __exit__(self,*_):
        self.stack.close()
        # Mode changes must not race a still-retiring matrix; never delete
        # another owner's nodes or links just to make a new route ready.
        deadline=time.monotonic()+.6
        while time.monotonic()<deadline:
            try:
                snapshot=self.read_graph()
                if not any((x.get("type")==NODE and str(props(x).get("node.name","")).startswith(prefix(self.token)))
                           or (x.get("type")==LINK and props(x).get(TAG)==self.token) for x in snapshot):break
            except (ValueError,RuntimeError,OSError,KeyError,TypeError,subprocess.SubprocessError):break
            time.sleep(.025)

    def readback(self):
        snapshot=self.read_graph()
        if self.process.poll() is not None or self._route(snapshot)!=self.route:
            raise ValueError("SPLIT OWNER CHANGED")
        capture,pins,observed=exact_split(snapshot,self.route,self.token,self.process.pid)
        if pins!=self.pins:raise ValueError("SPLIT IDENTITY CHANGED")
        return capture,observed

    def validate(self):
        _,observed=self.readback()
        if abs(observed-self.balance)>1e-5:raise ValueError("SPLIT CONTROL CHANGED")
        return True

    def set_balance(self,value):
        value=normalized_balance(value)
        self.validate();capture,_=self.readback()
        params=[x for side in ("L","R") for key,gain in gains(value).items() for x in (f"sum{side}:{key}",gain)]
        self._emit("set-param "+str(capture["id"])+" Props "+json.dumps({"params":params},separators=(",",":")))
        deadline=time.monotonic()+.5
        while True:
            _,observed=self.readback()
            if abs(observed-value)<1e-5:
                self.balance=value;return observed
            if time.monotonic()>=deadline:raise ValueError("SPLIT BALANCE DID NOT VERIFY")
            time.sleep(.02)
