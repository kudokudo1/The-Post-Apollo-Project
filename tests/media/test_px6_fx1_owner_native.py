"""Private production-room/control-owner and QML request/readback witness."""
from contextlib import ExitStack
import array
import json
import os
from pathlib import Path
import subprocess
import shutil
import sys
import time
import wave
import test_socket_defined_audio_patch as f
from px6_speaker_mix import PREFIX,STRIPS,SpeakerMix
from px6_speaker_session import SpeakerOutput
from px6_fx1_control import Fx1Control
from px6_fx1_reverb import RATE,ROOMS,TAG,write_room_ir
from media_deck_patch import props


def main():
    f.assert_private_graph();runtime=Path(os.environ['XDG_RUNTIME_DIR'])
    class Session:
        fixture=True;prefix=PREFIX;directory=runtime
        graph=staticmethod(f.graph);command=staticmethod(f.command)
    # All authored presets are generated locally, stereo, bounded and wet-only.
    for preset,(duration,predelay) in ROOMS.items():
        path=runtime/(preset+'.wav');write_room_ir(path,preset)
        with wave.open(str(path),'rb') as wav:
            assert (wav.getnchannels(),wav.getsampwidth(),wav.getframerate(),wav.getnframes())==(2,4,RATE,round(duration*RATE))
            data=array.array('i',wav.readframes(wav.getnframes()))
        assert not any(data[:round(predelay*RATE)*2])
        assert data[::2]!=data[1::2] and any(data[round(duration*RATE*.7)*2:]),preset
        assert max(abs(x) for x in data)<2**30,preset
    def wire(source,target):
        ids=(source,target);mapping=f.wait_for(lambda:p if all(i in (p:=f.key_to_ports()) for i in ids) else None)
        f.command('pw-link',str(mapping[source]),str(mapping[target]))
    raw=runtime/'room-diagnostic.raw';block=array.array('h',[0])*(RATE*2*4)
    for lane in (0,1):block[12000*4+lane]=12000
    for lane in (2,3):block[62400*4+lane]=8000
    with raw.open('wb') as stream:
        for _ in range(20):block.tofile(stream)
    recording=runtime/'room-main.raw'
    def no_effect():return not any(props(x).get('node.name','').startswith(PREFIX+'fx1-') or props(x).get(TAG) for x in f.graph())
    with ExitStack() as stack,SpeakerMix(session=Session(),insert_targets=STRIPS+("main",) if os.environ.get("PA_TEST_FX2_LIVE")=="1" or os.environ.get("PA_TEST_TRACK_LIVE")=="1" or os.environ.get("PA_TEST_INSERT_ALL")=="1" else ()) as mix:
        f.command('pw-cli','create-node','adapter','{ factory.name=support.null-audio-sink node.name=fixture-fx-physical media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }')
        physical=f.eventually_endpoint('fixture-fx-physical')
        spk=stack.enter_context(SpeakerOutput(mix,physical.serial));mix._publish(output=str(physical.serial))
        owner=stack.enter_context(Fx1Control(mix));assert no_effect()
        f.start(stack,f.cat_args('-r','room-main-witness'),stdout=stack.enter_context(recording.open('wb')))
        for ch in ('FL','FR'):wire((mix.speaker_name,'monitor_'+ch),('room-main-witness','input_'+ch))
        f.start(stack,['pw-cat','-p','-a','--rate',str(RATE),'--channels','4','--channel-map','AUX0,AUX1,AUX2,AUX3',
                      '--format','s16','--target','0','-P','{ node.name=room-diagnostic }','-'],stdin=stack.enter_context(raw.open('rb')))
        for i,strip in enumerate(('lib','wx')):
            for j,ch in enumerate(('FL','FR')):wire(('room-diagnostic',f'output_AUX{2*i+j}'),(mix.input_name(strip),'playback_'+ch))
        repo=Path(__file__).resolve().parents[2];script=repo/'scripts/audio/px6_fx1_client.py'
        def watch(process,timeout=10):
            deadline=time.monotonic()+timeout
            while process.poll() is None and time.monotonic()<deadline:
                snapshot=mix.graph()
                if not spk.ready(snapshot):
                    if mix.insert_rack:
                        for target in mix.insert_rack.targets:
                            try:mix.insert_rack.read_target(snapshot,target)
                            except (ValueError,RuntimeError,KeyError) as exc:
                                print("INSERT_TARGET_DIAGNOSTIC",target,exc,flush=True)
                    raise AssertionError("private speaker no longer exact")
                owner.tick(snapshot);time.sleep(.03)
            try:return process.communicate(timeout=.2)
            except subprocess.TimeoutExpired:
                SpeakerMix._stop(process);out,err=process.communicate();raise AssertionError((out,err))
        def command(op,value=None,track=None,epoch=None,ok=True):
            req={'epoch':epoch or mix.epoch,'op':op}
            if op!='status':req['value']=value
            if track:req['track']=track
            process=subprocess.Popen([sys.executable,'-B',str(script),json.dumps(req)],stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
            out,err=watch(process)
            data=json.loads(out);assert bool(data.get('ok'))==ok,(req,data,err)
            return data
        state=command('status');assert not state['enabled'] and not state['active'] and state['return']==.5 and not any(state['sends'].values())
        command('enabled',True,epoch='0'*32,ok=False);assert no_effect()
        command('send',1.2,'lib',ok=False);assert no_effect()
        if any(os.environ.get(key)=="1" for key in ("PA_TEST_FX1_LIVE","PA_TEST_FX2_LIVE","PA_TEST_TRACK_LIVE")):
            os.link(runtime / "mix.json", runtime / "px6-speaker-mix.json")
            config=runtime/"sway-fx.conf"
            config.write_text("xwayland disable\noutput HEADLESS-1 mode --custom 1800x1440\nseat seat0 fallback true\n")
            env=dict(os.environ,WLR_BACKENDS="headless",WLR_RENDERER="pixman",WLR_LIBINPUT_NO_DEVICES="1",WLR_HEADLESS_OUTPUTS="1",QT_QPA_PLATFORM="wayland",QT_QUICK_BACKEND="software",POST_APOLLO_PX6_SPEAKER_MIX="1",PA_PX6_FX_WIDTH=os.environ.get("PA_PX6_FX_WIDTH","520"))
            for key in ("DISPLAY","WAYLAND_DISPLAY","WAYLAND_SOCKET","SWAYSOCK"):env.pop(key,None)
            compositor=runtime/"sway-private";shutil.copyfile("/usr/bin/sway",compositor);compositor.chmod(0o755)
            comp=subprocess.Popen([str(compositor),"--unsupported-gpu","-c",str(config)],stdout=stack.enter_context((runtime/"sway-fx.log").open("wb")),stderr=subprocess.STDOUT,env=env)
            stack.callback(SpeakerMix._stop,comp)
            env["WAYLAND_DISPLAY"]=f.wait_for(lambda:next((p.name for p in runtime.glob("wayland-*") if p.is_socket()),None))
            time.sleep(.4)
            assert comp.poll() is None,(runtime/"sway-fx.log").read_text()
            env["QT_WAYLAND_SHELL_INTEGRATION"]="xdg-shell"
            env.pop("SWAYSOCK",None)
            shell_root=runtime/"fx-mounted-entry";shell_root.mkdir()
            for folder in ("assets","components","doc","modules","scripts","services","widgets"):(shell_root/folder).symlink_to(repo/folder,target_is_directory=True)
            shell=shell_root/"shell.qml";shell.write_bytes((repo/"tests/fixtures"/("MediaDeckPx6TrackLiveNative.qml" if os.environ.get("PA_TEST_TRACK_LIVE")=="1" else "MediaDeckPx6FxTwoLiveNative.qml" if os.environ.get("PA_TEST_FX2_LIVE")=="1" else "MediaDeckPx6FxOneNative.qml")).read_bytes())
            mounted_log=runtime/"mounted.log"
            with mounted_log.open("w") as log:
                process=subprocess.Popen(["/usr/bin/qs","--no-color","-p",str(shell)],env=env,stdout=log,stderr=subprocess.STDOUT,text=True)
                watch(process,40)
            out,err=mounted_log.read_text(),""
            marker="PX6_TRACK_LIVE_NATIVE_PASS" if os.environ.get("PA_TEST_TRACK_LIVE")=="1" else "PX6_FX_TWO_LIVE_NATIVE_PASS" if os.environ.get("PA_TEST_FX2_LIVE")=="1" else "PX6_FX_ONE_NATIVE_PASS"
            assert process.returncode==0 and marker in out+err,(out+err)[-10000:]+(runtime/"sway-fx.log").read_text()[-4000:]
            print(next(line for line in (out+err).splitlines() if marker in line),flush=True)
            f.wait_for(no_effect)
            return
        # Actual production QML owner and its coalescing command bridge.
        shell_root=runtime/'fx-owner-entry';shell_root.mkdir()
        for folder in ('assets','components','doc','modules','scripts','services','widgets'):(shell_root/folder).symlink_to(repo/folder,target_is_directory=True)
        shell=shell_root/'shell.qml';shell.write_bytes(Path(__file__).with_name('Px6FxOneOwnerNative.qml').read_bytes())
        process=subprocess.Popen(['/usr/bin/qs','--no-color','-p',str(shell)],env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_QUICK_BACKEND='software',PA_FX1_EPOCH=mix.epoch),stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
        out,err=watch(process,20);assert process.returncode==0 and 'PX6_FX1_QML_OWNER_PASS' in out+err,(out+err)[-8000:]
        print('PX6_FX1_QML_OWNER_PASS',flush=True);f.wait_for(no_effect)
        # Real dense room kernel is exercised via the same public owner entry.
        command('preset','SMALL');command('send',.8,'lib');command('return',.5)
        assert no_effect();state=command('enabled',True);assert state['active']
        def measure(active):
            time.sleep(.65);start=recording.stat().st_size
            f.wait_for(lambda:recording.stat().st_size>=start+int(RATE*4*4.2),timeout=6)
            with recording.open('rb') as stream:
                stream.seek(start);data=array.array('h',stream.read(int(RATE*4*4.2)))
            for channel in (data[::2],data[1::2]):
                seen={'lib':[],'wx':[]}
                for i,value in enumerate(channel):
                    if abs(value)<6000 or i+int(.54*RATE)>=len(channel):continue
                    group='lib' if abs(value)>10000 else 'wx'
                    early=max(abs(v) for v in channel[i+int(.012*RATE):i+int(.14*RATE)])
                    dense=sum(abs(v) for v in channel[i+int(.15*RATE):i+int(.45*RATE)])
                    seen[group].append((early,dense))
                assert seen['lib'] and seen['wx'],seen
                if active:assert min(v[0] for v in seen['lib'])>250 and min(v[1] for v in seen['lib'])>100,seen
                else:assert max(v[0] for v in seen['lib'])<150 and max(v[1] for v in seen['lib'])<150,seen
                assert max(v[0] for v in seen['wx'])<150 and max(v[1] for v in seen['wx'])<150,seen
                print('FX1_ROOM_SIGNAL',active,seen,flush=True)
        measure(True)
        assert not command('return',0)['active'];f.wait_for(no_effect);measure(False)
        assert command('return',.5)['active']
        # A foreign parameter write is not a valid owner readback; retire
        # instead of displaying a preset that is no longer processing.
        capture=next(x for x in f.graph() if props(x).get('node.name')==PREFIX+'fx1-send')
        f.command('pw-cli','set-param',str(capture['id']),'Props','{ params: [ "mixL:Gain 2" 0.1 ] }')
        f.wait_for(lambda:not owner.verify_effect())
        owner.tick(mix.graph());f.wait_for(no_effect)
        assert not command('status')['enabled']
        assert command('enabled',True)['active']
        # Exact owned link loss is real, not a fabricated failure state.
        tagged=[x for x in f.graph() if x['type']=='PipeWire:Interface:Link' and props(x).get(TAG)]
        assert tagged;f.command('pw-cli','destroy',str(tagged[0]['id']))
        owner.tick(mix.graph());f.wait_for(no_effect)
        state=command('status');assert not state['active'] and not state['enabled'] and state['error']
        assert spk.ready();measure(False)
    assert not (runtime/'fx1.sock').exists() and not (runtime/'fx1-state.json').exists()
    print('PX6_FX1_ROOM_CONTROL_OWNER_PASS',flush=True)

if __name__=='__main__':main()
