"""Stock PipeWire FX1 wet-bus signal proof; no devices or musical content."""
from contextlib import ExitStack
import array
import math
import os
from pathlib import Path
import time
import test_socket_defined_audio_patch as f
from px6_speaker_mix import PREFIX, STRIPS, SpeakerMix
from px6_fx1_reverb import PrivateFx1Reverb, RATE, TAG, config_for
from media_deck_patch import props


def main():
    f.assert_private_graph()
    runtime=Path(os.environ['XDG_RUNTIME_DIR'])
    class Session:
        fixture=True
        prefix=PREFIX
        directory=runtime
        graph=staticmethod(f.graph)
        command=staticmethod(f.command)
    def wire(source, target):
        ids=(source,target)
        mapping=f.wait_for(lambda:p if all(i in (p:=f.key_to_ports()) for i in ids) else None)
        f.command('pw-link',str(mapping[source]),str(mapping[target]))
    raw=runtime/'diagnostic-impulses.raw'
    # Two phase-locked, differently sized stereo impulse trains; unlike music,
    # their sole purpose is measuring dry and wet path response.
    block=array.array('h',[0])*(RATE*4)
    for lane in (0,1):block[12000*4+lane]=12000
    for lane in (2,3):block[33600*4+lane]=8000
    with raw.open('wb') as stream:
        for _ in range(40):block.tofile(stream)
    recording=runtime/'main.raw'
    with ExitStack() as stack,SpeakerMix(session=Session()) as mix:
        f.start(stack,f.cat_args('-r','fx-main-witness'),stdout=stack.enter_context(recording.open('wb')))
        for ch in ('FL','FR'):wire((mix.speaker_name,'monitor_'+ch),('fx-main-witness','input_'+ch))
        f.start(stack,['pw-cat','-p','-a','--rate',str(RATE),'--channels','4','--channel-map','AUX0,AUX1,AUX2,AUX3',
                      '--format','s16','--target','0','-P','{ node.name=fx-diagnostic-impulses }','-'],stdin=stack.enter_context(raw.open('rb')))
        for i,strip in enumerate(('lib','wx')):
            for j,ch in enumerate(('FL','FR')):wire(('fx-diagnostic-impulses',f'output_AUX{2*i+j}'),(mix.input_name(strip),'playback_'+ch))
        def observe():
            # Drain prior filters' wet tail then read only new samples.
            time.sleep(.35);start=recording.stat().st_size
            f.wait_for(lambda:recording.stat().st_size>=start+int(RATE*4*2.25),timeout=5)
            with recording.open('rb') as stream:
                stream.seek(start);values=array.array('h',stream.read(int(RATE*4*2.25)))
            return values[::2],values[1::2]
        def event_levels(signal):
            peaks=[];last=-1000
            for i,value in enumerate(signal):
                if abs(value)>6000 and i-last>200:
                    peaks.append((i,abs(value)));last=i
            measured={"lib":[],"wx":[]}
            for i,peak in peaks:
                if i+int(.31*RATE)>=len(signal):continue
                key="lib" if peak>10000 else "wx"
                wet_start=i+int(.025*RATE);wet_end=i+int(.30*RATE)
                late=max(abs(x) for x in signal[wet_start:wet_end])
                # The largest wet reflection is the first known tap. The
                # three following taps must retain their exact spacing and
                # descending amplitude, independent of graph block latency.
                first=max(range(wet_start,i+int(.085*RATE)),key=lambda j:abs(signal[j]))
                tail=tuple(max(abs(v) for v in signal[first+int(ms*.001*RATE)-96:first+int(ms*.001*RATE)+97])
                           for ms in (0,55,120,180))
                measured[key].append((peak,late,tail))
            return measured
        def check(wet=None,return_gain=1):
            observed=[event_levels(channel) for channel in observe()]
            print('FX1_SIGNAL',wet,observed,flush=True)
            for channel in observed:
                for strip in ('lib','wx'):
                    assert channel[strip],(strip,channel)
                    if strip==wet:
                        for peak,late,tail in channel[strip]:
                            expected=tuple(peak*return_gain*g for g in (.4,.2,.1,.05))
                            assert all(abs(actual-want)<max(30,want*.08) for actual,want in zip(tail,expected)),(tail,expected)
                    else:assert max(x[1] for x in channel[strip])<150,channel
            return observed
        check()
        try:config_for('fx-unused','',('lib','main'))
        except ValueError:pass
        else:raise AssertionError('MAIN admitted as FX send')
        with PrivateFx1Reverb(mix,STRIPS) as fx:
            assert fx.ready();check()
            # Plan refuses a synthetic back-edge before creating any links.
            fake=f.graph()+[{'id':999999,'type':'PipeWire:Interface:Link','info':{
                'output-node-id':mix.speaker[0],'input-node-id':mix.playback['lib'][0],
                'output-port-id':999991,'input-port-id':999992}}]
            try:fx.plan(fake)
            except ValueError as error:assert 'feedback' in str(error),error
            else:raise AssertionError('FX1 feedback was not refused')
            fx.set_send('lib',0.8);assert fx.ready();check() # return still zero
            fx.set_return(1);assert fx.ready();check('lib')
            fx.set_return(.5);assert fx.ready();check('lib',.5)
            fx.set_return(1)
            fx.set_send('lib',0);fx.set_send('wx',0.8);assert fx.ready();check('wx')
            # Actual post-fader/mute tap: muted WX contributes neither dry
            # nor wet after the finite response decays. Other dry lane remains.
            mix.set_strip('wx',muted=True)
            muted=[event_levels(channel) for channel in observe()]
            assert all(not c['wx'] and c['lib'] and max(x[1] for x in c['lib'])<150 for c in muted),muted
            mix.set_strip('wx',muted=False)
            fx.set_send('wx',0);fx.set_return(0);assert fx.ready();check()
            for mode in (-1,1.1,float('nan')):
                try:fx.set_send('lib',mode)
                except ValueError:pass
                else:raise AssertionError('FX1 accepted unbounded control')
        f.wait_for(lambda:not any(props(x).get('node.name','').startswith(PREFIX+'fx1-') for x in f.graph()))
        assert not any(props(x).get(TAG) for x in f.graph())
        check()
    print('PX6_FX1_PRIVATE_WET_BUS_PASS',flush=True)

if __name__=='__main__':main()
