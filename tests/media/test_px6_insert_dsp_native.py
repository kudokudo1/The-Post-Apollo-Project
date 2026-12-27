"""Private native proof of real replaceable capture/playback DSP, not a wet send."""
from contextlib import ExitStack
import array
import json
import math
import os
from pathlib import Path
import subprocess
import time
import test_socket_defined_audio_patch as f
from px6_speaker_mix import SpeakerMix,node
from media_deck_patch import props

PREFIX="pa-patch-fixture-insert-"
RATE=48000

def config(prefix):
    nodes=[];links=[]
    def stage(name,label,control=None):
        row={"type":"builtin","name":name,"label":label}
        if control is not None:row["control"]=control
        nodes.append(row)
    def link(a,b):links.append({"output":a,"input":b})
    # One shared LFO for stereo phase coherence. No second audio stream.
    stage("lfo","sine",{"Freq":2.0,"Ampl":.4,"Offset":.6,"Phase":0})
    for side in ("L","R"):
        stage("src"+side,"copy")
        stage("low"+side,"bq_lowpass",{"Freq":600.0,"Q":.707})
        stage("high"+side,"bq_highpass",{"Freq":600.0,"Q":.707})
        stage("trem"+side,"mult")
        stage("drive"+side,"linear",{"Mult":4.0,"Add":0.0})
        stage("clip"+side,"clamp",{"Min":-.35,"Max":.35})
        stage("result"+side,"mixer",{f"Gain {i}":float(i==1) for i in range(1,6)})
        for name in ("low","high","drive"):link("src"+side+":Out",name+side+":In")
        link("src"+side+":Out","trem"+side+":In 1")
        link("lfo:Out","trem"+side+":In 2")
        link("drive"+side+":Out","clip"+side+":In")
        for i,name in enumerate(("src","low","high","trem","clip"),1):
            link(name+side+":Out","result"+side+":In "+str(i))
    base={"node.autoconnect":False,"node.dont-fallback":True,"node.dont-reconnect":True,"node.passive":True,
          "audio.channels":2,"audio.position":["FL","FR"]}
    return {"filter.graph":{"nodes":nodes,"links":links,"inputs":["srcL:In","srcR:In"],"outputs":["resultL:Out","resultR:Out"]},
            "capture.props":{"node.name":prefix+"capture","media.class":"Stream/Input/Audio","stream.capture.sink":True,**base},
            "playback.props":{"node.name":prefix+"playback","media.class":"Stream/Output/Audio",**base}}

def main():
    f.assert_private_graph();runtime=Path(os.environ["XDG_RUNTIME_DIR"])
    raw=runtime/"insert-probe.raw";output=runtime/"insert-capture.raw"
    f.make_tone(raw,220,4000)
    def sink(name):
        f.command("pw-cli","create-node","adapter","{ factory.name=support.null-audio-sink node.name="+name+" media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }")
        return f.eventually_endpoint(name)
    source=sink(PREFIX+"ingress");dest=sink(PREFIX+"sum")
    def wire(a,b):
        keys=f.wait_for(lambda:p if all(i in (p:=f.key_to_ports()) for i in (a,b)) else None)
        f.command("pw-link",str(keys[a]),str(keys[b]))
    with ExitStack() as stack:
        child=subprocess.Popen(["/usr/bin/pw-cli"],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,text=True)
        stack.callback(SpeakerMix._stop,child)
        def emit(s):child.stdin.write(s+"\n");child.stdin.flush()
        emit("load-module libpipewire-module-filter-chain "+json.dumps(config(PREFIX),separators=(",",":")))
        f.eventually_endpoint(PREFIX+"capture");f.eventually_endpoint(PREFIX+"playback")
        cap=node(f.graph(),PREFIX+"capture","Stream/Input/Audio");play=node(f.graph(),PREFIX+"playback","Stream/Output/Audio")
        assert props(cap)["client.id"]==props(play)["client.id"]
        f.start(stack,f.cat_args("-p","insert-probe"),stdin=stack.enter_context(raw.open("rb")))
        f.start(stack,f.cat_args("-r","insert-observe"),stdout=stack.enter_context(output.open("wb")))
        for ch in ("FL","FR"):
            wire(("insert-probe","output_"+ch),(source.name,"playback_"+ch))
            wire((source.name,"monitor_"+ch),(PREFIX+"capture","input_"+ch))
            wire((PREFIX+"playback","output_"+ch),(dest.name,"playback_"+ch))
            wire((dest.name,"monitor_"+ch),("insert-observe","input_"+ch))
        def readback():
            a=node(f.graph(),PREFIX+"capture","Stream/Input/Audio")
            data={}
            for row in a["info"]["params"]["Props"]:
                values=row.get("params",[]);data.update(zip(values[::2],values[1::2]))
            return data
        def switch(index):
            params=[x for side in ("L","R") for i in range(1,6) for x in (f"result{side}:Gain {i}",float(i==index))]
            emit("set-param "+str(cap["id"])+" Props "+json.dumps({"params":params},separators=(",",":")))
            f.wait_for(lambda:all(abs(readback().get(k,-10)-v)<1e-5 for k,v in zip(params[::2],params[1::2])))
        def capture(seconds=.3):
            time.sleep(.25);start=output.stat().st_size
            extent=round(RATE*4*seconds)
            f.wait_for(lambda:output.stat().st_size>=start+extent,timeout=seconds+2)
            with output.open("rb") as stream:stream.seek(start);return stream.read(extent)
        dry=f.measure(capture(),(220,4000));print("INSERT_DRY",dry,flush=True)
        assert min(dry)>7000
        switch(2);low=f.measure(capture(),(220,4000));print("INSERT_LOWPASS",low,flush=True)
        assert low[0]>dry[0]*.9 and low[1]<dry[1]*.1
        switch(3);high=f.measure(capture(),(220,4000));print("INSERT_HIGHPASS",high,flush=True)
        assert high[0]<dry[0]*.2 and high[1]>dry[1]*.9
        switch(4);pcm=array.array("h",capture(1.5));data=pcm[::2],pcm[1::2]
        envelope=[[math.sqrt(sum(v*v for v in ch[i:i+2400])/2400) for i in range(0,len(ch)-2399,2400)] for ch in data]
        print("INSERT_TREMOLO",[(min(e),max(e)) for e in envelope],flush=True)
        assert all(max(e)>4500 and min(e)<max(e)*.3 for e in envelope)
        assert max(abs(a/max(envelope[0])-b/max(envelope[1])) for a,b in zip(*envelope))<.08
        switch(5);pcm=capture();vals=array.array("h",pcm);print("INSERT_CLAMP",max(abs(v) for v in vals),f.measure(pcm,(660,12000)),flush=True)
        assert 11000<max(abs(v) for v in vals)<11700
        assert min(f.measure(pcm,(660,12000)))>500
        switch(1);restored=f.measure(capture(),(220,4000));assert all(abs(a-b)<100 for a,b in zip(dry,restored)),(dry,restored)
        # Existing fader operates on exact output stream after processing.
        f.command("wpctl","set-volume",str(play["id"]),".5")
        quieter=f.measure(capture(),(220,4000));assert all(.10<a/b<.15 for a,b in zip(quieter,dry)),quieter
    f.wait_for(lambda:not any(props(x).get("node.name") in (PREFIX+"capture",PREFIX+"playback") for x in f.graph()))
    print("PX6_INSERT_NATIVE_STREAM_PASS",flush=True)

if __name__=="__main__":main()
