"""Actual session seam, MAIN processing, post-fader tap and master readback."""
from contextlib import ExitStack
import json
import os
import subprocess
import sys
from pathlib import Path
import time
import test_socket_defined_audio_patch as f
from px6_speaker_mix import PREFIX,STRIPS,SpeakerMix,node
from px6_speaker_session import SpeakerOutput
from px6_insert_rack import DEFAULTS,TAG
from px6_fx1_reverb import PrivateFx1Reverb
from px6_fx1_control import Fx1Control
from media_deck_patch import props

RATE=48000

def main():
    f.assert_private_graph();runtime=Path(os.environ["XDG_RUNTIME_DIR"])
    class Session:
        fixture=True;prefix=PREFIX;directory=runtime
        graph=staticmethod(f.graph);command=staticmethod(f.command)
    def sink(name):
        f.command("pw-cli","create-node","adapter","{ factory.name=support.null-audio-sink node.name="+name+" media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }")
        return f.eventually_endpoint(name)
    def wire(a,b):
        ids=f.wait_for(lambda:p if all(i in (p:=f.key_to_ports()) for i in (a,b)) else None)
        f.command("pw-link",str(ids[a]),str(ids[b]))
    physical=sink("insert-rack-physical")
    targets=STRIPS+("main",) if os.environ.get("PA_TEST_INSERT_ALL")=="1" else ("lib","main")
    with ExitStack() as stack,SpeakerMix(session=Session(),insert_targets=targets) as mix,SpeakerOutput(mix,physical.serial) as speaker:
        mix._publish(output=str(physical.serial))
        rack=mix.insert_rack
        def feed(label,target,pair):
            raw=runtime/(label+".raw");f.make_tone(raw,*pair)
            f.start(stack,f.cat_args("-p",label),stdin=stack.enter_context(raw.open("rb")))
            for ch in ("FL","FR"):wire((label,"output_"+ch),(mix.input_name(target),"playback_"+ch))
        def monitor(label,target):
            path=runtime/(label+".raw")
            f.start(stack,f.cat_args("-r",label),stdout=stack.enter_context(path.open("wb")))
            for ch in ("FL","FR"):wire((target,"monitor_"+ch),(label,"input_"+ch))
            return path
        main=monitor("rack-main-witness",mix.speaker_name)
        heard=monitor("rack-speaker-witness",physical.name)
        raw=monitor("rack-raw-cue",mix.input_name("lib"))
        pre=monitor("rack-pre-sum",mix.sum_name)
        lib=(220,4000);wx=(550,770)
        feed("rack-library","lib",lib);feed("rack-weather","wx",wx)
        def measure(path,pair):
            size=path.stat().st_size
            f.wait_for(lambda:path.stat().st_size>size+48000)
            with path.open("rb") as audio:audio.seek(-19200,2);return f.measure(audio.read(),pair)
        initial=measure(main,lib);weather=measure(main,wx)
        assert min(initial)>7000 and min(weather)>7000,(initial,weather)
        assert rack.ready() and speaker.ready() and all(mix._wired(f.graph(),s) for s in STRIPS)
        pins=dict(mix.playback);main_identity=mix.speaker
        settings=dict(DEFAULTS,cutoff=21)
        assert rack.apply("lib","filter",settings,True)["active"]
        low=measure(main,lib)
        assert low[0]>initial[0]*.9 and low[1]<initial[1]*.1,low
        assert min(measure(main,wx))>7000 and min(measure(raw,lib))>7000
        # Selecting another insert type is a scoped replacement, not a second
        # active insert. Moving the target restores the prior strip dry.
        settings=dict(DEFAULTS,cutoff=75)
        rack.apply("lib","filter",settings,True)
        high=measure(main,lib)
        assert high[0]<initial[0]*.3 and high[1]>initial[1]*.9,high
        rack.apply("main","filter",dict(DEFAULTS,cutoff=21),True)
        main_filtered=measure(main,lib);pre_dry=measure(pre,lib)
        assert main_filtered[0]>initial[0]*.9 and main_filtered[1]<initial[1]*.1,main_filtered
        assert min(pre_dry)>7000 and min(measure(raw,lib))>7000
        # Master still acts on canonical MAIN monitor, not raw pre-cue.
        f.command("wpctl","set-volume",str(mix.speaker[0]),".5")
        quiet=measure(main,lib);quiet_heard=measure(heard,lib)
        assert .10<quiet[0]/main_filtered[0]<.15 and .10<quiet_heard[0]/main_filtered[0]<.15,(quiet,quiet_heard)
        f.command("wpctl","set-volume",str(mix.speaker[0]),"1")
        assert not rack.apply("main","filter",dict(DEFAULTS,cutoff=50),True)["active"]
        assert min(measure(main,lib))>7000 and min(measure(main,wx))>7000
        rack.apply("main","filter",dict(DEFAULTS),False)
        mix.set_strip("lib",gain=.5)
        assert .10<measure(main,lib)[0]/initial[0]<.15
        assert min(measure(raw,lib))>7000 and min(measure(main,wx))>7000
        mix.set_strip("lib",gain=1)
        # Actual FX I takes the same post-fader stream and returns to
        # the pre-main sum. Its own verifier retains exact ownership.
        with PrivateFx1Reverb(mix,STRIPS) as wet:
            assert wet.ready() and rack.ready() and speaker.ready()
            wet.set_send("lib",.2);wet.set_return(.2)
            assert wet.ready() and rack.ready()
            rack.apply("lib","tremolo",dict(DEFAULTS,tremolo=30),True)
            assert wet.ready() and rack.ready() and speaker.ready()
            rack.apply("main","distortion",dict(DEFAULTS,distortion=1),True)
            assert wet.ready() and rack.ready() and speaker.ready()
            rack.apply("main","distortion",dict(DEFAULTS),False)
        assert pins==mix.playback and main_identity==mix.speaker and rack.ready()
        # Same existing FX I socket and owner tick, no second service.
        with Fx1Control(mix) as control:
            client=Path(__file__).resolve().parents[2]/"scripts/audio/px6_fx1_client.py"
            def request(op,value=None,track=None,ok=True,epoch=None):
                data={"epoch":epoch or mix.epoch,"op":op}
                if op!="status":data["value"]=value
                if track:data["track"]=track
                process=subprocess.Popen([sys.executable,"-B",str(client),json.dumps(data)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
                deadline=time.monotonic()+8
                while process.poll() is None and time.monotonic()<deadline:
                    control.tick(mix.graph());time.sleep(.02)
                if process.poll() is None:SpeakerMix._stop(process)
                out,err=process.communicate()
                result=json.loads(out);assert result.get("ok") is ok,(data,result,err)
                return result
            status=request("status")["insert"];assert status["available"] and set(status["targets"])==set(targets) and not status["active"]
            request("insert",{"target":"lib","mode":"crusher","settings":dict(DEFAULTS),"enabled":True},ok=False)
            request("insert",{"target":"lib","mode":"filter","settings":dict(DEFAULTS,cutoff=21),"enabled":True},epoch="0"*32,ok=False)
            request("send",.2,"lib");request("enabled",True)
            result=request("insert",{"target":"lib","mode":"tremolo","settings":dict(DEFAULTS,tremolo=28),"enabled":True})
            assert result["insert"]["active"] and result["insert"]["target"]=="lib" and result["insert"]["settings"]["tremolo"]==28
            assert result["active"] and control.effect.ready() and rack.ready()
            result=request("insert",{"target":"main","mode":"distortion","settings":dict(DEFAULTS,distortion=2),"enabled":True})
            assert result["insert"]["active"] and result["insert"]["target"]=="main" and result["active"] and rack.active_target=="main"
            request("insert",{"target":"main","mode":"filter","settings":dict(DEFAULTS),"enabled":True})
            assert rack.active_target is None and not request("status")["insert"]["active"]
            capture=node(f.graph(),rack.stem("lib")+"-capture","Stream/Input/Audio")
            f.command("pw-cli","set-param",str(capture["id"]),"Props",'{ params: [ "resultL:Gain 1" 0.6 ] }')
            f.wait_for(lambda:not rack.ready())
            f.refuses(lambda:rack.apply("lib","tremolo",dict(DEFAULTS),True))
            control.tick(mix.graph())
            assert rack.ready() and rack.active_target is None and control.effect.ready()
            result=request("status")
            assert result["insert"]["available"] and not result["insert"]["active"] and not result["insert"]["enabled"] and result["insert"]["error"]
            assert result["active"]
            request("enabled",False)
            print("PX6_INSERT_SHARED_CONTROL_PASS",flush=True)
        with ExitStack() as rogue:
            f.start(rogue,f.cat_args("-r","unexpected-insert-observer"))
            wire((mix.input_name("lib")+"-playback","output_FL"),("unexpected-insert-observer","input_FL"))
            assert not rack.ready_links(),"arbitrary observer admitted as numeric peak"
        f.wait_for(rack.ready_links)
        print("PX6_INSERT_SESSION_NATIVE_PASS",targets,initial,low,high,main_filtered,quiet,flush=True)
    f.wait_for(lambda:not any(props(x).get(TAG) for x in f.graph()))
if __name__=="__main__":main()
