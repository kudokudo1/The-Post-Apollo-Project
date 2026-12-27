"""Measure a possible centered split input matrix in disposable PipeWire."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import subprocess
import time
import test_socket_defined_audio_patch as f
from px6_speaker_mix import SpeakerMix, node
from media_deck_patch import props

PREFIX='pa-patch-fixture-split-matrix-'

def config():
    no_auto={'node.autoconnect':False,'node.dont-fallback':True,'node.dont-reconnect':True}
    gains={'Gain 1':.5,'Gain 2':.5}
    return {'filter.graph':{'nodes':[
        {'type':'builtin','name':'tip','label':'copy'},
        {'type':'builtin','name':'ring','label':'copy'},
        {'type':'builtin','name':'sumL','label':'mixer','control':gains},
        {'type':'builtin','name':'sumR','label':'mixer','control':gains}],
        'links':[{'output':source+':Out','input':target+':In '+str(i+1)}
                  for i,source in enumerate(('tip','ring')) for target in ('sumL','sumR')],
        'inputs':['tip:In','ring:In'],'outputs':['sumL:Out','sumR:Out']},
        'capture.props':{'node.name':PREFIX+'input','media.class':'Audio/Sink','node.virtual':True,'priority.session':0,'audio.channels':2,'audio.position':['FL','FR'],**no_auto},
        'playback.props':{'node.name':PREFIX+'output','audio.channels':2,'audio.position':['FL','FR'],**no_auto}}

def main():
    f.assert_private_graph()
    runtime=Path(os.environ['XDG_RUNTIME_DIR']);raw=runtime/'split-probe.raw';result=runtime/'split-observed.raw'
    f.make_tone(raw,440,660)
    def wire(a,b):
        ids=f.wait_for(lambda:p if all(i in (p:=f.key_to_ports()) for i in (a,b)) else None)
        f.command('pw-link',str(ids[a]),str(ids[b]))
    with ExitStack() as stack:
        child=subprocess.Popen(['/usr/bin/pw-cli'],stdin=subprocess.PIPE,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,text=True)
        stack.callback(SpeakerMix._stop,child)
        def emit(s):
            child.stdin.write(s+'\n');child.stdin.flush()
        emit('load-module libpipewire-module-filter-chain '+json.dumps(config(),separators=(',',':')))
        f.eventually_endpoint(PREFIX+'input');f.eventually_endpoint(PREFIX+'output')
        f.start(stack,f.cat_args('-p','split-probe'),stdin=stack.enter_context(raw.open('rb')))
        f.start(stack,f.cat_args('-r','split-observe'),stdout=stack.enter_context(result.open('wb')))
        for ch in ('FL','FR'):
            wire(('split-probe','output_'+ch),(PREFIX+'input','playback_'+ch))
            wire((PREFIX+'output','output_'+ch),('split-observe','input_'+ch))
        def readback():
            capture=node(f.graph(),PREFIX+'input','Audio/Sink')
            params={}
            for item in capture['info']['params']['Props']:
                pairs=item.get('params',[])
                params.update(zip(pairs[::2],pairs[1::2]))
            return capture,params
        def set_pan(pan):
            cap,_=readback();left=(1-pan)/2;right=(1+pan)/2
            params=[x for side in ('L','R') for x in (f'sum{side}:Gain 1',left,f'sum{side}:Gain 2',right)]
            emit('set-param '+str(cap['id'])+' Props '+json.dumps({'params':params},separators=(',',':')))
            f.wait_for(lambda:all(abs(readback()[1].get(k,-10)-v)<1e-5 for k,v in zip(params[::2],params[1::2])))
        def measure():
            time.sleep(.3);size=result.stat().st_size
            f.wait_for(lambda:result.stat().st_size>size+48000)
            with result.open('rb') as audio:
                audio.seek(-19200,2);data=audio.read()
            return f.measure(data,(440,440)),f.measure(data,(660,660))
        center=measure();print('SPLIT_CENTER',center,flush=True)
        assert min(center[0])>1500 and min(center[1])>1500
        assert max(center[0])-min(center[0])<100 and max(center[1])-min(center[1])<100
        set_pan(-1);left=measure();print('SPLIT_TIP',left,flush=True)
        assert min(left[0])>center[0][0]*1.8 and max(left[1])<150
        set_pan(1);right=measure();print('SPLIT_RING',right,flush=True)
        assert min(right[1])>center[1][0]*1.8 and max(right[0])<150
        set_pan(0);reset=measure();assert all(abs(a-b)<150 for pair,other in zip(center,reset) for a,b in zip(pair,other))
    f.wait_for(lambda:not any(str(props(x).get('node.name','')).startswith(PREFIX) for x in f.graph()))
    print('PX6_SPLIT_MATRIX_NATIVE_PASS',flush=True)

if __name__=='__main__':main()
