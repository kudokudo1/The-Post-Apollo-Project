"""Real per-track gain/filter/EQ/balance before owned fader/FX; no devices."""
from contextlib import ExitStack
import array
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import time
import test_socket_defined_audio_patch as f
from px6_speaker_mix import PREFIX,STRIPS,SpeakerMix,node
from px6_speaker_session import SpeakerOutput
from px6_insert_rack import DEFAULTS,TRACK_DEFAULTS,TRACKS
from px6_fx1_control import Fx1Control
from media_deck_patch import props

RATE=48000

def main():
    f.assert_private_graph();runtime=Path(os.environ["XDG_RUNTIME_DIR"])
    class Session:
        fixture=True;prefix=PREFIX;directory=runtime
        graph=staticmethod(f.graph);command=staticmethod(f.command)
    f.command("pw-cli","create-node","adapter","{ factory.name=support.null-audio-sink node.name=fixture-track-physical media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }")
    physical=f.eventually_endpoint("fixture-track-physical")
    def wire(a,b):
        ids=f.wait_for(lambda:p if all(i in (p:=f.key_to_ports()) for i in (a,b)) else None)
        f.command("pw-link",str(ids[a]),str(ids[b]))
    frequencies=(50,1000,12000)
    raw=runtime/"track-diagnostic.raw";data=array.array("h")
    for i in range(RATE):
        level=round(sum(1200*math.sin(2*math.pi*hz*i/RATE) for hz in frequencies))
        data.extend((level,level))
    with raw.open("wb") as stream:
        for _ in range(50):data.tofile(stream)
    with ExitStack() as stack,SpeakerMix(session=Session(),insert_targets=STRIPS+("main",)) as mix,SpeakerOutput(mix,physical.serial) as speaker:
        mix._publish(output=str(physical.serial))
        rack=mix.insert_rack
        assert set(rack.track_settings)==set(TRACKS)
        def monitor(label,target):
            path=runtime/(label+".raw")
            f.start(stack,f.cat_args("-r",label),stdout=stack.enter_context(path.open("wb")))
            for ch in ("FL","FR"):wire((target,"monitor_"+ch),(label,"input_"+ch))
            return path
        main=monitor("track-main",mix.speaker_name)
        pre=monitor("track-raw",mix.input_name("lib"))
        f.start(stack,f.cat_args("-p","track-diagnostic"),stdin=stack.enter_context(raw.open("rb")))
        other=runtime/"track-wx.raw";f.make_tone(other,550,770)
        f.start(stack,f.cat_args("-p","track-wx"),stdin=stack.enter_context(other.open("rb")))
        for ch in ("FL","FR"):
            wire(("track-diagnostic","output_"+ch),(mix.input_name("lib"),"playback_"+ch))
            wire(("track-wx","output_"+ch),(mix.input_name("wx"),"playback_"+ch))
        def frame(path):
            size=path.stat().st_size
            f.wait_for(lambda:path.stat().st_size>size+48000)
            with path.open("rb") as stream:stream.seek(-38400,2);return stream.read()
        def measure(path):return [f.measure(frame(path),(hz,hz)) for hz in frequencies]
        def approx(actual,expected,tol=.06):
            return all(abs(a-b)<=max(25,abs(b)*tol) for a,b in zip(actual,expected))
        baseline=measure(main);raw_base=measure(pre);assert all(min(pair)>1100 for pair in baseline)
        assert all(approx(a,b) for a,b in zip(baseline,raw_base))
        ids=dict(mix.playback)
        def apply(**kwargs):return rack.apply_track("lib",dict(TRACK_DEFAULTS,**kwargs))
        apply(gain=-6);trim=measure(main)
        assert all(approx(a,[v*10**(-6/20) for v in b]) for a,b in zip(trim,baseline)),trim
        assert all(approx(a,b) for a,b in zip(measure(pre),raw_base))
        apply(gain=6);boost=measure(main)
        assert all(approx(a,[v*10**(.3) for v in b]) for a,b in zip(boost,baseline)),boost
        mix.set_strip("lib",gain=.5);faded=measure(main)
        assert all(approx(a,[v*.125 for v in b]) for a,b in zip(faded,boost)),faded
        mix.set_strip("lib",gain=1)
        apply(pan=0);left=measure(main)
        assert all(abs(a[0]-b[0])<100 and a[1]<60 for a,b in zip(left,baseline)),left
        apply(pan=100);right=measure(main)
        assert all(a[0]<60 and abs(a[1]-b[1])<100 for a,b in zip(right,baseline)),right
        apply(filter=-10);low=measure(main)
        assert min(low[0])>1000 and max(low[2])<150,low
        apply(filter=12);high=measure(main)
        assert max(high[0])<150 and min(high[2])>1000,high
        apply(low=-12,mid=6,high=-12);eq=measure(main);print("PX6_TRACK_EQ_SIGNAL",baseline,eq,flush=True)
        assert max(eq[0])<min(baseline[0])*.5 and min(eq[1])>min(baseline[1])*1.65 and max(eq[2])<min(baseline[2])*.65,eq
        assert all(approx(a,b) for a,b in zip(measure(pre),raw_base))
        assert min(f.measure(frame(main),(550,770)))>7000
        apply();assert all(approx(a,b) for a,b in zip(measure(main),baseline))
        assert ids==mix.playback and speaker.ready() and rack.ready()
        # Real shared socket, independent target settings, and FX bank bypass
        # cannot reset trim or EQ just because reverb/insert are disabled.
        with Fx1Control(mix) as owner:
            client=Path(__file__).resolve().parents[2]/"scripts/audio/px6_fx1_client.py"
            def req(op,value=None,track=None,ok=True):
                payload={"epoch":mix.epoch,"op":op}
                if op!="status":payload["value"]=value
                if track:payload["track"]=track
                process=subprocess.Popen([sys.executable,"-B",str(client),json.dumps(payload)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
                deadline=time.monotonic()+8
                while process.poll() is None and time.monotonic()<deadline:
                    owner.tick(mix.graph());time.sleep(.02)
                if process.poll() is None:SpeakerMix._stop(process)
                out,err=process.communicate();result=json.loads(out)
                assert result.get("ok") is ok,(payload,result,err)
                return result
            assert req("status")["tracks"]["available"]
            req("track",dict(TRACK_DEFAULTS,gain=19),"lib",False)
            req("track",dict(TRACK_DEFAULTS),"main",False)
            req("track",dict(TRACK_DEFAULTS,gain=-3,low=-5,pan=65),"lib")
            req("track",dict(TRACK_DEFAULTS,mid=4),"wx")
            req("send",.15,"lib");req("enabled",True)
            result=req("insert",{"target":"lib","mode":"tremolo","enabled":True,"settings":dict(DEFAULTS)})
            assert result["active"] and result["insert"]["active"] and result["tracks"]["settings"]["lib"]["low"]==-5
            result=req("track",dict(TRACK_DEFAULTS,gain=-4,low=-5,pan=65),"lib")
            assert result["active"] and result["insert"]["active"] and result["tracks"]["settings"]["wx"]["mid"]==4
            req("enabled",False);result=req("insert",{"target":"lib","mode":"tremolo","enabled":False,"settings":dict(DEFAULTS)})
            assert not result["active"] and not result["insert"]["active"] and result["tracks"]["settings"]["lib"]["gain"]==-4
            # Foreign parameter mutation refuses target control and restores
            # exact rack baseline; readback must not retain the old values.
            capture=node(f.graph(),rack.stem("lib")+"-capture","Stream/Input/Audio")
            f.command("pw-cli","set-param",str(capture["id"]),"Props",'{ params: [ "trimL:Mult" 0.2 ] }')
            f.wait_for(lambda:not rack.ready());owner.tick(mix.graph())
            result=req("status")
            assert rack.ready() and result["tracks"]["settings"]["lib"]==TRACK_DEFAULTS and result["tracks"]["error"]
            assert result["tracks"]["settings"]["wx"]==TRACK_DEFAULTS
        print("PX6_TRACK_PROCESSING_NATIVE_PASS",flush=True)
if __name__=="__main__":main()
