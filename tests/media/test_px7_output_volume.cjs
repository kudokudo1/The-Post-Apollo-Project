const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const read=f=>fs.readFileSync(path.join(__dirname,'../..',f),'utf8');
const geo={};vm.runInNewContext(read('widgets/MediaDeckPx7OrbGeometry.js').replace('.pragma library',''),geo);
for(const r of [70,85,100,125,160,190]) for(const orb of [true,false]) {
    const scale=orb?geo.viewPoint(geo.identity(),1,0,r*.60,r).x:1;
    const cap=Math.max(geo.viewPoint(geo.identity(),r*.236,0,r*.695,r).x,(r+4)*.27);
    const width=orb?r*1.19:(r+4)*2,height=orb?r*1.40:(r+4)*2;
    const bands=geo.outputMenuBands(width,height,r,cap,scale);
    for(const band of [bands.upper,bands.lower]){
        assert.ok(band.width>24&&band.height>=18,JSON.stringify({r,orb,band}));
        for(const y of [band.y,band.y+band.height]) for(const x of [band.x,band.x+band.width]){
            assert.ok(Math.hypot((x-width/2)*scale,(y-height/2)*scale)<=r-3+.01);
            assert.ok(Math.abs((y-height/2)*scale)>=cap+4-.01);
        }
    }
}
const code=read('widgets/MediaDeckW.qml');
const at=code.indexOf('                function requestGain(value)',code.indexOf('id: outputPickerGeometry'));
const body=code.slice(at,code.indexOf('                function finish()',at));
const ticket={},calls=[],owner={requestMixerGain:(n,t)=>{calls.push([n,t]);return t===ticket&&n>=0&&n<=100;}};
const state={gainAvailable:true,gainTicket:ticket,heldGainTicket:ticket,outputVolume:{stepGestureActive:true},playbackOwner:owner};
vm.runInNewContext(body,state);
assert.equal(state.requestGain(47.1),true);assert.deepEqual(calls,[[47,ticket]]);
state.heldGainTicket={};assert.equal(state.requestGain(66),false);assert.equal(calls.length,1);
state.outputVolume.stepGestureActive=false;state.gainAvailable=false;assert.equal(state.requestGain(70),false);assert.equal(calls.length,1);
state.gainAvailable=true;assert.equal(state.requestGain(Infinity),false);
assert.match(code,/onGainTicketChanged: if \(outputVolume.stepGestureActive\) outputVolume.cancelStepPreview\(\)/);
const transport=read('widgets/MediaDeckRecorderTransport.qml');assert.match(transport,/mixerGainRequested\(percent\)/);assert.match(transport,/volume: Math.max\(0, Math.min\(100, recorder.mixerGainPercent\)\) \/ 100/);
console.log('PX7_OUTPUT_VOLUME_PASS');
