"""Native, session-owned track conditioning and FX II with stable strip streams.

One pw-cli client owns the graph instances and exact links. The original
strip capture/playback names and fader remain; MAIN's processing is before
its canonical, master-controlled monitor. No device or default writes.
"""
from contextlib import ExitStack
import json
import math
import subprocess
import time
from uuid import uuid4

from media_deck_patch import CHANNELS, ports, props
from px6_speaker_mix import STRIPS, SpeakerMix, node, signature

TAG="post-apollo.px6.insert-rack"
FX1_TAG="post-apollo.px6.fx1"
MODES=("filter","distortion","tremolo")
TARGETS=STRIPS+("main",)
DEFAULTS={"cutoff":50,"resonance":0,"distortion":0,"tremolo":50}
TRACKS=STRIPS[:6]
TRACK_DEFAULTS={"gain":0,"pan":50,"filter":0,"low":0,"mid":0,"high":0}
TRACK_CUTOFFS=(20,31,50,63,80,100,125,160,250,400,630,1000,1600,2500,4000,6300,8000,10000,12500,16000,20000)
TRACK_EQ={"low":("bq_lowshelf",100.0,.707),"mid":("bq_peaking",1000.0,1.0),"high":("bq_highshelf",8000.0,.707)}
NODE="PipeWire:Interface:Node"
LINK="PipeWire:Interface:Link"


def normalize(settings):
    if not isinstance(settings,dict) or set(settings)!=set(DEFAULTS):
        raise ValueError("EXACT FX II SETTINGS REQUIRED")
    for key,value in settings.items():
        if type(value) is not int or not 0<=value<=(3 if key=="distortion" else 99):
            raise ValueError("FX II SETTING OUT OF RANGE")
    return dict(settings)


def profile(mode,settings):
    settings=normalize(settings)
    if mode not in MODES:raise ValueError("FX II MODE NOT WIRED")
    parameters={}
    if mode=="filter":
        cutoff=settings["cutoff"]
        if cutoff==50:return 1,parameters
        index=2 if cutoff<50 else 3
        freq=40*(20000/40)**(cutoff/49) if cutoff<50 else 20*(20000/20)**((cutoff-51)/48)
        q=.707+2.293*settings["resonance"]/99
        for side in ("L","R"):
            stem=("low" if index==2 else "high")+side
            parameters.update({stem+":Freq":freq,stem+":Q":q})
        return index,parameters
    if mode=="tremolo":
        parameters["lfo:Freq"]=.5+11.5*(settings["tremolo"]/99)**2
        return 4,parameters
    drive,limit=((1.4,.8),(2.2,.65),(3.3,.5),(5.,.35))[settings["distortion"]]
    for side in ("L","R"):
        parameters.update({"drive"+side+":Mult":drive,"clip"+side+":Min":-limit,"clip"+side+":Max":limit})
    return 5,parameters


def mixer_gains(index=1):
    return {f"result{side}:Gain {i}":float(i==index) for side in ("L","R") for i in range(1,9)}


def normalize_track(settings):
    if not isinstance(settings,dict) or set(settings)!=set(TRACK_DEFAULTS):
        raise ValueError("EXACT TRACK SETTINGS REQUIRED")
    for key,value in settings.items():
        lo,hi=(0,100) if key=="pan" else (-len(TRACK_CUTOFFS),len(TRACK_CUTOFFS)) if key=="filter" else (-18,18)
        if type(value) is not int or not lo<=value<=hi:
            raise ValueError("TRACK PARAMETER OUT OF RANGE")
    return dict(settings)


def track_profile(settings):
    settings=normalize_track(settings)
    gain=10**(settings["gain"]/20)
    pan=settings["pan"]/100
    filt=settings["filter"];filter_index=2 if filt<0 else 3 if filt>0 else 1
    conditioning=any(settings[key] for key in ("gain","filter","low","mid","high"))
    result={}
    for side in ("L","R"):
        result[f"trim{side}:Mult"]=gain
        result[f"pan{side}:Mult"]=min(1,2*(1-pan) if side=="L" else 2*pan)
        for i in range(1,9):
            result[f"trkFilterMix{side}:Gain {i}"]=float(i==filter_index)
            result[f"trkCondition{side}:Gain {i}"]=float(i==(2 if conditioning else 1))
        if filt<0:result[f"trkLP{side}:Freq"]=TRACK_CUTOFFS[len(TRACK_CUTOFFS)+filt]
        elif filt>0:result[f"trkHP{side}:Freq"]=TRACK_CUTOFFS[filt-1]
        for band in TRACK_EQ:
            result[f"eq{band.capitalize()}{side}:Gain"]=settings[band]
    return result


def config(stem, *, track=False):
    nodes=[];links=[]
    def stage(name,label,control=None):
        row={"type":"builtin","name":name,"label":label}
        if control is not None:row["control"]=control
        nodes.append(row)
    def link(a,b):links.append({"output":a,"input":b})
    stage("lfo","sine",{"Freq":2.0,"Ampl":.4,"Offset":.6,"Phase":0})
    for side in ("L","R"):
        stage("src"+side,"copy")
        if track:
            stage("ingress"+side,"copy")
            stage("trim"+side,"linear",{"Mult":1.0,"Add":0.0})
            stage("trkLP"+side,"bq_lowpass",{"Freq":20000.0,"Q":.707,"Gain":0.0})
            stage("trkHP"+side,"bq_highpass",{"Freq":20.0,"Q":.707,"Gain":0.0})
            stage("trkFilterMix"+side,"mixer",{f"Gain {i}":float(i==1) for i in range(1,9)})
            stage("trkCondition"+side,"mixer",{f"Gain {i}":float(i==1) for i in range(1,9)})
            stage("pan"+side,"linear",{"Mult":1.0,"Add":0.0})
            for band,(label,frequency,q) in TRACK_EQ.items():
                stage("eq"+band.capitalize()+side,label,{"Freq":frequency,"Q":q,"Gain":0.0})
            link("ingress"+side+":Out","trim"+side+":In")
            link("ingress"+side+":Out","trkCondition"+side+":In 1")
            link("trim"+side+":Out","trkFilterMix"+side+":In 1")
            link("trim"+side+":Out","trkLP"+side+":In")
            link("trim"+side+":Out","trkHP"+side+":In")
            link("trkLP"+side+":Out","trkFilterMix"+side+":In 2")
            link("trkHP"+side+":Out","trkFilterMix"+side+":In 3")
            link("trkFilterMix"+side+":Out","eqLow"+side+":In")
            link("eqLow"+side+":Out","eqMid"+side+":In")
            link("eqMid"+side+":Out","eqHigh"+side+":In")
            link("eqHigh"+side+":Out","trkCondition"+side+":In 2")
            link("trkCondition"+side+":Out","src"+side+":In")
        stage("low"+side,"bq_lowpass",{"Freq":600.0,"Q":.707,"Gain":0.0})
        stage("high"+side,"bq_highpass",{"Freq":600.0,"Q":.707,"Gain":0.0})
        stage("trem"+side,"mult")
        stage("drive"+side,"linear",{"Mult":4.0,"Add":0.0})
        stage("clip"+side,"clamp",{"Min":-.35,"Max":.35})
        stage("result"+side,"mixer",{f"Gain {i}":float(i==1) for i in range(1,9)})
        for name in ("low","high","drive"):link("src"+side+":Out",name+side+":In")
        link("src"+side+":Out","trem"+side+":In 1")
        link("lfo:Out","trem"+side+":In 2")
        link("drive"+side+":Out","clip"+side+":In")
        for i,name in enumerate(("src","low","high","trem","clip"),1):
            link(name+side+":Out","result"+side+":In "+str(i))
        if track:link("result"+side+":Out","pan"+side+":In")
    base={"node.autoconnect":False,"node.dont-fallback":True,"node.dont-reconnect":True,
          "node.passive":True,"audio.channels":2,"audio.position":["FL","FR"]}
    graph={"nodes":nodes,"links":links,"inputs":["ingressL:In","ingressR:In"] if track else ["srcL:In","srcR:In"],
           "outputs":["panL:Out","panR:Out"] if track else ["resultL:Out","resultR:Out"]}
    controls={row["name"]+":"+key:value for row in nodes for key,value in row.get("control",{}).items()}
    return {"filter.graph":graph,
            "capture.props":{"node.name":stem+"-capture","media.class":"Stream/Input/Audio","stream.capture.sink":True,**base},
            "playback.props":{"node.name":stem+"-playback","media.class":"Stream/Output/Audio",**base}},controls


def observed_controls(capture):
    result={}
    for entry in capture.get("info",{}).get("params",{}).get("Props",[]):
        raw=entry.get("params",[])
        if not isinstance(raw,list) or len(raw)%2:continue
        for key,value in zip(raw[::2],raw[1::2]):
            if not isinstance(key,str):continue
            if key in result:raise ValueError("AMBIGUOUS FX II CONTROL")
            if type(value) in (int,float) and math.isfinite(value):result[key]=value
    return result


def same(expected,actual):
    return all(key in actual and math.isclose(value,actual[key],rel_tol=2e-6,abs_tol=2e-6) for key,value in expected.items())


def exact_peak_tap(entries,edge,playback):
    """Existing numeric playback meter is an exact passive observer, not
    a competing signal route. Admit no arbitrary recorder or output node.
    """
    info=edge["info"]
    if info.get("output-node-id")!=playback["id"] or props(edge).get("link.passive") is not True:
        return False
    matches=[x for x in entries if x.get("type")==NODE and x["id"]==info.get("input-node-id")]
    if len(matches)!=1:return False
    meter=matches[0];p=props(meter)
    required={"node.dont-fallback":True,"node.dont-reconnect":True,"node.dont-move":True,
              "node.passive":True,"stream.monitor":True,"stream.capture.sink":False,"resample.peaks":True}
    if p.get("node.name")!="post-apollo-playback-meter" or p.get("application.name")!="pw-cat" or p.get("media.class")!="Stream/Input/Audio" or p.get("node.rate")!="1/16000":
        return False
    if str(p.get("target.object"))!=str(signature(playback)[1]) or any(p.get(k) is not v for k,v in required.items()):
        return False
    return not any(x.get("type")==LINK and x.get("info",{}).get("output-node-id")==meter["id"] for x in entries)


class NativeInsertRack:
    def __init__(self,mix,targets):
        self.mix=mix;self.targets=tuple(targets)
        if "main" not in self.targets or not set(self.targets)<=set(TARGETS) or len(set(self.targets))!=len(self.targets):
            raise ValueError("FX II REQUIRES DISTINCT OWNED TARGETS AND MAIN")
        self.token=uuid4().hex;self.stack=ExitStack();self.process=None
        self.pins={};self.expected={};self.active_target=None;self.active_mode=None;self.active_index=1
        self.enabled=False;self.settings=dict(DEFAULTS)
        self.track_settings={t:dict(TRACK_DEFAULTS) for t in self.targets if t in TRACKS}

    def stem(self,target):
        return self.mix.prefix+"main-insert" if target=="main" else self.mix.input_name(target)

    def _emit(self,message):
        if self.process is None or self.process.poll() is not None:raise ValueError("FX II OWNER LOST")
        self.process.stdin.write(message+"\n");self.process.stdin.flush()

    def _node(self,entries,name,kind):
        value=node(entries,name,kind)
        clients=[x for x in entries if x.get("type")=="PipeWire:Interface:Client"
                 and x["id"]==props(value).get("client.id")
                 and str(props(x).get("pipewire.sec.pid"))==str(self.process.pid)]
        if len(clients)!=1:raise ValueError("FX II STREAM OWNER CHANGED")
        return value

    def _plan(self,entries,target):
        stem=self.stem(target)
        capture=self._node(entries,stem+"-capture","Stream/Input/Audio")
        playback=self._node(entries,stem+"-playback","Stream/Output/Audio")
        src,dst=(self.mix.sum,self.mix.speaker) if target=="main" else (self.mix.capture[target],self.mix.sum)
        src_node=node(entries,self.mix.sum_name if target=="main" else self.mix.input_name(target),"Audio/Sink")
        dst_node=node(entries,self.mix.speaker_name if target=="main" else self.mix.sum_name,"Audio/Sink")
        if signature(src_node)!=src or signature(dst_node)!=dst:raise ValueError("FX II SINK OWNER CHANGED")
        a=ports(entries,src[0],"out",monitor=True);b=ports(entries,capture["id"],"in")
        c=ports(entries,playback["id"],"out");d=ports(entries,dst[0],"in")
        steps=[(src[0],a[ch],capture["id"],b[ch]) for ch in CHANNELS]+[
            (playback["id"],c[ch],dst[0],d[ch]) for ch in CHANNELS]
        port_ids={p for _,out,_,incoming in steps for p in (out,incoming)}
        port_pins=tuple(sorted((x["id"],props(x).get("object.serial")) for x in entries
                              if x.get("type")=="PipeWire:Interface:Port" and x["id"] in port_ids))
        if len(port_pins)!=8 or any(x[1] is None for x in port_pins):raise ValueError("FX II PORT IDENTITY LOST")
        edges=[x for x in entries if x.get("type")==LINK and x.get("info") and
               (x["info"].get("input-node-id")==capture["id"] or
                x["info"].get("output-node-id")==playback["id"] or
                (target=="main" and x["info"].get("input-node-id")==dst[0]))]
        # FX I is a separately exact post-fader fanout; it may tap a
        # strip's playback stream, never MAIN. Its own verifier owns it.
        wet=[x for x in entries if x.get("type")==NODE and props(x).get("node.name")==self.mix.prefix+"fx1-send"]
        if target!="main" and len(wet)==1:
            edges=[x for x in edges if not (x["info"].get("output-node-id")==playback["id"] and
                   x["info"].get("input-node-id")==wet[0]["id"] and isinstance(props(x).get(FX1_TAG),str))]
        if target!="main":
            edges=[x for x in edges if not exact_peak_tap(entries,x,playback)]
        return capture,playback,(signature(capture),signature(playback),src,dst,port_pins),steps,edges

    def __enter__(self):
        try:
            self.process=subprocess.Popen(["/usr/bin/pw-cli"],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,text=True)
            self.stack.callback(SpeakerMix._stop,self.process)
            for target in self.targets:
                graph,expected=config(self.stem(target),track=target in self.track_settings);self.expected[target]=expected
                self._emit("load-module libpipewire-module-filter-chain "+json.dumps(graph,separators=(",",":")))
            deadline=time.monotonic()+5
            while True:
                try:
                    snapshot=self.mix.graph()
                    planned={t:self._plan(snapshot,t) for t in self.targets};break
                except (RuntimeError,ValueError) as error:
                    if isinstance(error,ValueError) and str(error)!="both independent stereo ports are required":raise
                    if self.process.poll() is not None or time.monotonic()>=deadline:raise
                    time.sleep(.03)
            steps=[]
            for target,(capture,playback,pins,wires,edges) in planned.items():
                if edges:raise ValueError("FOREIGN FX II CONNECTION")
                self.pins[target]=pins;steps+=wires
            for step in steps:
                self._emit("create-link "+" ".join(map(str,step))+f" {{ object.linger=false {TAG}={self.token} }}")
            deadline=time.monotonic()+3
            while not self.ready():
                if self.process.poll() is not None or time.monotonic()>=deadline:raise ValueError("FX II EXACT STREAMS DID NOT VERIFY")
                time.sleep(.035)
            return self
        except BaseException:
            self.stack.close();raise

    def __exit__(self,*_):self.stack.close()

    def read_target(self,snapshot,target):
        capture,playback,pins,steps,edges=self._plan(snapshot,target)
        actual={(x["info"]["output-port-id"],x["info"]["input-port-id"]) for x in edges}
        desired={(a,b) for _,a,_,b in steps}
        owned_clients={x["id"] for x in snapshot if x.get("type")=="PipeWire:Interface:Client"
                       and str(props(x).get("pipewire.sec.pid"))==str(self.process.pid)}
        if pins!=self.pins[target] or actual!=desired or len(edges)!=len(desired) or any(
                props(x).get(TAG)!=self.token or props(x).get("client.id") not in owned_clients for x in edges):
            raise ValueError("FX II EXACT LINK OR STREAM IDENTITY CHANGED")
        return capture,playback,observed_controls(capture)

    def ready_links(self,snapshot=None):
        if self.process is None or self.process.poll() is not None:return False
        snapshot=self.mix.graph() if snapshot is None else snapshot
        try:
            return all(self.read_target(snapshot,t) for t in self.targets)
        except (ValueError,RuntimeError,KeyError):return False

    def ready(self,snapshot=None):
        if self.process is None or self.process.poll() is not None:return False
        snapshot=self.mix.graph() if snapshot is None else snapshot
        try:return all(same(self.expected[t],self.read_target(snapshot,t)[2]) for t in self.targets)
        except (ValueError,RuntimeError,KeyError):return False

    def _set(self,target,changed):
        capture,_,actual=self.read_target(self.mix.graph(),target)
        if not same(self.expected[target],actual):raise ValueError("FX II CONTROL OWNER CHANGED")
        expected=dict(self.expected[target]);expected.update(changed)
        params=[v for pair in changed.items() for v in pair]
        self._emit("set-param "+str(capture["id"])+" Props "+json.dumps({"params":params},separators=(",",":")))
        deadline=time.monotonic()+.5
        while True:
            _,_,after=self.read_target(self.mix.graph(),target)
            if same(expected,after):
                self.expected[target]=expected;return
            if time.monotonic()>=deadline:raise ValueError("FX II CONTROL DID NOT VERIFY")
            time.sleep(.02)

    def apply(self,target,mode,settings,enabled):
        if target not in self.targets or mode not in MODES or type(enabled) is not bool:
            raise ValueError("FX II TARGET OR MODE NOT WIRED")
        settings=normalize(settings);index,parameters=profile(mode,settings)
        if not self.ready():raise ValueError("FX II OWNER OR CONTROL CHANGED")
        active=enabled and index!=1
        if self.active_target is not None and (self.active_target!=target or self.active_mode!=mode or self.active_index!=index or not active):
            self._set(self.active_target,mixer_gains());self.active_target=self.active_mode=None;self.active_index=1
        if active:
            self._set(target,parameters)
            if self.active_target is None:
                self._set(target,mixer_gains(index));self.active_target=target;self.active_mode=mode;self.active_index=index
        self.enabled=enabled;self.settings=settings
        if not self.ready():raise ValueError("FX II READBACK LOST")
        return {"target":target,"mode":mode,"enabled":enabled,"active":active,"settings":dict(settings)}

    def apply_track(self,target,settings):
        if target not in self.track_settings:raise ValueError("TRACK PROCESSOR UNAVAILABLE")
        settings=normalize_track(settings)
        if not self.ready():raise ValueError("TRACK OWNER OR CONTROL CHANGED")
        self._set(target,track_profile(settings))
        self.track_settings[target]=settings
        if not self.ready():raise ValueError("TRACK EXACT READBACK LOST")
        return dict(settings)

    def recover_dry(self):
        """Restore only our own exact processing controls after tampering.
        Never reconnect or overwrite a foreign route.
        """
        if not self.ready_links():raise ValueError("FX II LINK OWNER LOST")
        for target in self.targets:
            capture,_,_=self.read_target(self.mix.graph(),target)
            _,expected=config(self.stem(target),track=target in self.track_settings)
            # First retire the processed branch, then restore bounded controls.
            for settings in (mixer_gains(),expected):
                params=[v for pair in settings.items() for v in pair]
                self._emit("set-param "+str(capture["id"])+" Props "+json.dumps({"params":params},separators=(",",":")))
                deadline=time.monotonic()+.5
                while True:
                    _,_,actual=self.read_target(self.mix.graph(),target)
                    if same(settings,actual):break
                    if time.monotonic()>=deadline:raise ValueError("FX II DRY RESTORE DID NOT VERIFY")
                    time.sleep(.02)
            self.expected[target]=expected
        self.active_target=self.active_mode=None;self.active_index=1;self.enabled=False
        self.settings=dict(DEFAULTS)
        self.track_settings={t:dict(TRACK_DEFAULTS) for t in self.track_settings}
        if not self.ready():raise ValueError("FX II DRY RESTORE LOST")
        return True

    def owned_serials(self):
        return tuple(p[1] for pins in self.pins.values() for p in pins[:2])
