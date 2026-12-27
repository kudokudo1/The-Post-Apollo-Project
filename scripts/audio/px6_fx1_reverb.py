"""Owned FX1 wet bus, shared by the exact speaker session and private witness.

A single stock PipeWire mixer/convolver graph receives exact post-fader strip
fanouts and returns only wet audio to the owned MAIN bus. No music, external
impulse responses, default device, or independent effect process per strip.
"""
from contextlib import ExitStack
import array
import json
import math
import random
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from uuid import uuid4
import wave

from media_deck_patch import CHANNELS, assert_private_graph, links, ports, props
from px6_speaker_mix import STRIPS, SpeakerMix, node, signature

TAG = "post-apollo.px6.fx1"
RATE = 48000
TAPS = ((40,.5),(95,.25),(160,.125),(220,.0625))
# Bounded, deterministic stereo room responses. DRONE is a long decay,
# not a synthesized musical drone. No external impulse files are loaded.
ROOMS = {"LIGHT":(.32,.012),"SMALL":(.55,.016),"MEDIUM":(.95,.022),"LARGE":(1.6,.032),"DRONE":(2.2,.040)}


def write_probe_ir(path):
    """Known wet-only response, for signal qualification, not a final preset."""
    samples=array.array('h',[0])*(RATE//4)
    for ms, amplitude in TAPS:
        samples[ms*48]=round(32767*amplitude)
    with wave.open(str(path),'wb') as wav:
        wav.setparams((1,2,RATE,0,'NONE','not compressed'))
        wav.writeframes(samples.tobytes())


def write_room_ir(path,preset):
    if preset not in ROOMS:raise ValueError("unknown FX1 room")
    duration,predelay=ROOMS[preset]
    length=round(duration*RATE);delay=round(predelay*RATE)
    channels=[]
    for side in range(2):
        rng=random.Random(0xA90+side*1021+list(ROOMS).index(preset)*67)
        result=[0.0]*length
        # Distinct early reflections and a diffuse filtered exponential tail.
        for i,amp in enumerate((.23,.12,.08,.05,.035)):
            pos=delay+round((.011*i+.0018*side*i)*RATE)
            if pos<length:result[pos]+=amp*(-1 if (i+side)%3==2 else 1)
        tail_start=min(length,delay+round(.024*RATE));tail=[];smooth=0.0
        for j in range(tail_start,length):
            smooth=.55*smooth+.45*rng.uniform(-1,1)
            tail.append(smooth*math.exp(-math.log(1000)*(j-tail_start)/max(1,length-tail_start)))
        # Keep wet kernel bounded; preserve each independent normalized send.
        # As with MAIN dry summing, multiple loud tracks require gain staging.
        # Bound tail energy rather than making a long room imperceptibly
        # quiet by dividing by every sample. Zero-mean filtered diffusion
        # and the conservative default return avoid a constant gain boost.
        mean=sum(tail)/max(1,len(tail))
        tail=[v-mean*math.exp(-math.log(1000)*j/max(1,len(tail))) for j,v in enumerate(tail)]
        scale=.16/max(1e-12,math.sqrt(sum(v*v for v in tail)))
        for j,value in enumerate(tail,tail_start):result[j]+=value*scale
        channels.append(result)
    pcm=array.array('i')
    for left,right in zip(*channels):pcm.extend((round(left*2147483647),round(right*2147483647)))
    if sys.byteorder!='little':pcm.byteswap()
    with wave.open(str(path),'wb') as wav:
        wav.setparams((2,4,RATE,0,'NONE','not compressed'));wav.writeframes(pcm.tobytes())


def config_for(prefix, ir, strips, *, stereo_kernel=False):
    count=len(strips)
    if not 1<=count<=len(STRIPS) or len(set(strips))!=count or not set(strips)<=set(STRIPS):
        raise ValueError("FX1 requires distinct owned strips, never MAIN or return")
    controls={f"Gain {i}":0.0 for i in range(1,9)}
    aux=[f"AUX{i}" for i in range(2*count)]
    no_auto={"node.autoconnect":False,"node.dont-fallback":True,"node.dont-reconnect":True}
    return {"filter.graph":{"nodes":[
        {"type":"builtin","name":"mixL","label":"mixer","control":controls},
        {"type":"builtin","name":"mixR","label":"mixer","control":controls},
        {"type":"builtin","name":"wetL","label":"convolver","config":{"filename":str(ir),"channel":0}},
        {"type":"builtin","name":"wetR","label":"convolver","config":{"filename":str(ir),"channel":1 if stereo_kernel else 0}},
        {"type":"builtin","name":"returnL","label":"mixer","control":controls},
        {"type":"builtin","name":"returnR","label":"mixer","control":controls}],
        "links":[{"output":"mixL:Out","input":"wetL:In"},{"output":"mixR:Out","input":"wetR:In"},
                 {"output":"wetL:Out","input":"returnL:In 1"},{"output":"wetR:Out","input":"returnR:In 1"}],
        "inputs":[f"mix{side}:In {i}" for i in range(1,count+1) for side in ("L","R")],
        "outputs":["returnL:Out","returnR:Out"]},
        "capture.props":{"node.name":prefix+"send","media.class":"Audio/Sink","node.virtual":True,
                          "priority.session":0,"audio.channels":2*count,"audio.position":aux,**no_auto},
        "playback.props":{"node.name":prefix+"return","audio.channels":2,"audio.position":["FL","FR"],**no_auto}}


def reachable(entries, source, target):
    graph={}
    for item in entries:
        if item.get("type") == "PipeWire:Interface:Link" and item.get("info"):
            info=item["info"]
            graph.setdefault(info.get("output-node-id"),set()).add(info.get("input-node-id"))
    pending,seen=[source],set()
    while pending:
        current=pending.pop()
        if current==target:
            return True
        if current not in seen:
            seen.add(current);pending.extend(graph.get(current,()))
    return False


def exact_channels(entries, node_id, direction, channels):
    found={}
    for item in entries:
        if item.get("type")!="PipeWire:Interface:Port":continue
        p=props(item);ch=p.get("audio.channel")
        if p.get("node.id")==node_id and p.get("port.direction")==direction and ch in channels:
            if ch in found:raise ValueError("ambiguous FX1 port")
            found[ch]=item["id"]
    if set(found)!=set(channels):raise ValueError("missing exact FX1 ports")
    return found


def controls(node_entry):
    found={}
    for values in node_entry.get("info",{}).get("params",{}).get("Props",[]):
        items=values.get("params",[])
        if not isinstance(items,list) or len(items)%2:continue
        for key,value in zip(items[::2],items[1::2]):
            if isinstance(key,str) and any(key.startswith(prefix) for prefix in ("mixL:Gain ","mixR:Gain ","returnL:Gain ","returnR:Gain ")):
                if key in found:raise ValueError("ambiguous FX1 control")
                found[key]=value
    return found


class OwnedFx1Reverb:
    """One optional wet bus; only the existing explicit SpeakerMix owns it."""
    def __init__(self,mix,strips,*,preset="MEDIUM",probe=False):
        if mix.session is None:raise ValueError("FX1 requires an explicit speaker session")
        if mix.session.fixture:
            assert_private_graph()
        else:
            from px6_speaker_session import UserGraph
            exact=UserGraph()
            if probe or mix.session.directory!=exact.directory or mix.session.prefix!=exact.prefix:raise ValueError("FX1 requires the existing user speaker owner")
        if preset not in ROOMS:raise ValueError("unknown FX1 room")
        self.mix=mix;self.strips=tuple(strips);self.preset=preset;self.probe=probe
        self.token=uuid4().hex;self.prefix=mix.prefix+"fx1-"
        config_for(self.prefix,"",self.strips) # validate before process creation
        self.stack=ExitStack();self.process=None;self.pins=None;self.desired=None

    def _emit(self,command):
        if self.process is None or self.process.poll() is not None:raise ValueError("FX1 owner ended")
        self.process.stdin.write(command+'\n');self.process.stdin.flush()

    def _owned(self,entries,role,kind):
        result=node(entries,self.prefix+role,kind)
        if not any(c["type"]=="PipeWire:Interface:Client" and c["id"]==props(result).get("client.id")
                   and str(props(c).get("pipewire.sec.pid"))==str(self.process.pid) for c in entries):
            raise ValueError("FX1 node is not the exact worker's")
        return result

    def plan(self,entries):
        capture=self._owned(entries,"send","Audio/Sink");wet=self._owned(entries,"return","Stream/Output/Audio")
        main=node(entries,self.mix.sum_name,"Audio/Sink")
        canonical=node(entries,self.mix.speaker_name,"Audio/Sink")
        if signature(main)!=self.mix.sum or signature(canonical)!=self.mix.speaker or not self.mix.native_main_ready(entries):raise ValueError("MAIN owner changed")
        aux=exact_channels(entries,capture["id"],"in",[f"AUX{i}" for i in range(2*len(self.strips))])
        output=ports(entries,wet["id"],"out");main_in=ports(entries,main["id"],"in")
        steps=[];pins=[signature(capture),signature(wet),signature(main)]
        for i,strip in enumerate(self.strips):
            src=node(entries,self.mix.input_name(strip)+"-playback","Stream/Output/Audio")
            if signature(src)!=self.mix.playback[strip] or not self.mix._wired(entries,strip):raise ValueError("FX1 strip owner changed")
            if any(reachable(entries,n,src["id"]) for n in (main["id"],canonical["id"],capture["id"])):raise ValueError("FX1 feedback")
            pins.append(signature(src));outgoing=ports(entries,src["id"],"out")
            for j,ch in enumerate(CHANNELS):steps.append((src["id"],outgoing[ch],capture["id"],aux[f"AUX{2*i+j}"]))
        if any(reachable(entries,n,d) for n in (main["id"],canonical["id"]) for d in (wet["id"],capture["id"])):raise ValueError("FX1 return feedback")
        for ch in CHANNELS:steps.append((wet["id"],output[ch],main["id"],main_in[ch]))
        edges={item["id"]:item for item in entries if item.get("type")=="PipeWire:Interface:Link" and item.get("info")
               and (item["info"].get("input-node-id")==capture["id"] or item["info"].get("output-node-id")==wet["id"])}
        port_ids={ident for _,a,_,b in steps for ident in (a,b)}
        port_pins=tuple(sorted((entry["id"],props(entry).get("object.serial")) for entry in entries
                              if entry["type"]=="PipeWire:Interface:Port" and entry["id"] in port_ids))
        if len(port_pins)!=len(port_ids) or any(serial is None for _,serial in port_pins):raise ValueError("FX1 port identity missing")
        return capture,(tuple(pins),port_pins),steps,edges

    def __enter__(self):
        try:
            directory=self.stack.enter_context(tempfile.TemporaryDirectory(prefix="fx1-probe-",dir=self.mix.session.directory))
            ir=Path(directory)/"room.wav"
            if self.probe:write_probe_ir(ir)
            else:write_room_ir(ir,self.preset)
            self.process=subprocess.Popen(["/usr/bin/pw-cli"],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,text=True)
            self.stack.callback(SpeakerMix._stop,self.process)
            self._emit("load-module libpipewire-module-filter-chain "+json.dumps(config_for(self.prefix,ir,self.strips,stereo_kernel=not self.probe),separators=(',',':')))
            deadline=time.monotonic()+2
            while True:
                try:
                    capture,self.pins,steps,edges=self.plan(self.mix.graph());break
                except (RuntimeError,ValueError) as error:
                    # Native graph creates nodes before all port objects.
                    # Only missing startup geometry may settle; never wait
                    # through foreign identity, duplicate or feedback refusal.
                    if isinstance(error,ValueError) and str(error) not in ("missing exact FX1 ports","both independent stereo ports are required"):raise
                    if time.monotonic()>=deadline:raise
                    time.sleep(.03)
            if edges:raise ValueError("foreign FX1 link already present")
            self.desired={(a,b) for _,a,_,b in steps}
            for entry in steps:self._emit("create-link "+" ".join(map(str,entry))+f" {{ object.linger=false {TAG}={self.token} }}")
            deadline=time.monotonic()+1.5
            while not self.ready():
                if time.monotonic()>=deadline:raise ValueError("exact FX1 links did not verify")
                time.sleep(.03)
            return self
        except BaseException:
            self.stack.close();raise

    def __exit__(self,*_):
        self.stack.close()
        # A replacement preset never starts while the prior exact nodes
        # are still retiring from the server. No foreign node is removed.
        if self.pins:
            old=set(self.pins[0][:2]);deadline=time.monotonic()+.6
            while time.monotonic()<deadline:
                try:
                    remaining={signature(item) for item in self.mix.graph() if item["type"]=="PipeWire:Interface:Node"}
                    if not old & remaining:break
                except (OSError,ValueError,RuntimeError,TypeError,KeyError,subprocess.SubprocessError):break
                time.sleep(.025)

    def readback(self,snapshot=None):
        snapshot=self.mix.graph() if snapshot is None else snapshot
        capture,pins,steps,edges=self.plan(snapshot)
        actual={(e["info"]["output-port-id"],e["info"]["input-port-id"]) for e in edges.values()}
        if pins!=self.pins or {(a,b) for _,a,_,b in steps}!=self.desired or actual!=self.desired or len(edges)!=len(actual) or any(props(e).get(TAG)!=self.token for e in edges.values()):
            raise ValueError("FX1 owner/link changed")
        return capture,controls(capture)

    def ready(self,snapshot=None):
        try:self.readback(snapshot);return self.process.poll() is None
        except (RuntimeError,ValueError,OSError):return False

    def set_send(self,strip,level):
        if strip not in self.strips or type(level) not in (int,float) or not math.isfinite(level) or not 0<=level<=1:
            raise ValueError("FX1 send must target one owned strip at normalized level")
        index=self.strips.index(strip)+1
        return self._set_stereo([f"mix{side}:Gain {index}" for side in ("L","R")],level)

    def set_return(self,level):
        if type(level) not in (int,float) or not math.isfinite(level) or not 0<=level<=1:
            raise ValueError("FX1 return must be normalized")
        return self._set_stereo(["returnL:Gain 1","returnR:Gain 1"],level)

    def _set_stereo(self,names,level):
        capture,before=self.readback()
        if not all(name in before for name in names):raise ValueError("FX1 exact gain controls missing")
        self._emit("set-param "+str(capture["id"])+" Props "+json.dumps({"params":[names[0],level,names[1],level]},separators=(',',':')))
        deadline=time.monotonic()+.5
        while True:
            _,observed=self.readback()
            if all(abs(observed.get(key,-1)-level)<1e-5 for key in names):
                if any(observed.get(key)!=value for key,value in before.items() if key not in names):raise ValueError("unrelated FX1 control changed")
                return level
            if time.monotonic()>=deadline:raise ValueError("FX1 gain did not verify")
            time.sleep(.02)


class PrivateFx1Reverb(OwnedFx1Reverb):
    """Known sparse response only for disposable signal qualification."""
    def __init__(self,mix,strips):
        assert_private_graph()
        super().__init__(mix,strips,probe=True)
