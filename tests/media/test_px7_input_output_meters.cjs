const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const read=n=>fs.readFileSync(path.join(__dirname,'../..','widgets',n),'utf8');
const source=read('MediaDeckW.qml');
const meter=source.slice(source.indexOf('id: px7LevelMeters'),source.indexOf('id: recorderPiano',source.indexOf('id: px7LevelMeters')));
const method=name=>meter.match(new RegExp('function '+name+'\\([^]+?\\n            \\}'))[0];
const ctx=vm.createContext({});vm.runInContext(method('captureInputPeak')+'\n'+method('replayOutputPeak'),ctx);
const capture={panelOpen:true,phase:'recording',captureLeft:.2,captureRight:.7,replayLeft:.8,replayRight:.3,desiredReplay:'a',activeReplay:'a',retiringReplay:false};
const replay={playing:true,scrubbing:false,outputRouteReady:true,mixerMuted:false,mixerGainPercent:50};
assert.equal(ctx.captureInputPeak(capture),.7);assert.equal(ctx.replayOutputPeak(capture,replay),0);
capture.phase='idle';assert.equal(ctx.captureInputPeak(capture),0);assert.equal(ctx.replayOutputPeak(capture,replay),.4);
for(const patch of [{panelOpen:false},{phase:'paused'},{desiredReplay:''},{activeReplay:'b'},{retiringReplay:true},{replayLeft:0,replayRight:0}])
    assert.equal(ctx.replayOutputPeak({...capture,...patch},replay),0,JSON.stringify(patch));
for(const patch of [{playing:false},{scrubbing:true},{outputRouteReady:false},{mixerMuted:true},{mixerGainPercent:0}])
    assert.equal(ctx.replayOutputPeak(capture,{...replay,...patch}),0,JSON.stringify(patch));
assert.equal(ctx.replayOutputPeak(capture,null),0);
assert.equal(ctx.captureInputPeak({...capture,phase:'recording',captureLeft:0,captureRight:0}),0);
assert.equal(ctx.captureInputPeak({...capture,phase:'recording',panelOpen:false}),0);
assert.match(meter,/index === 0 \? px7LevelMeters.inputPeak : px7LevelMeters.outputPeak/);
assert.match(meter,/"IN" : "OUT"/);assert.match(meter,/mediaDeckPx7MeterCrossLine/);
const owner=read('MediaDeckTakeCapture.qml');
assert.match(owner,/capture.captureLeft = capture.captureRight = 0/);
assert.match(owner,/capture.replayLeft = capture.replayRight = 0/);
assert.match(owner,/Math.abs\(event.position - capture.replayMeterPosition\) > 450/);
assert.match(owner,/replayMeterExpiry.restart\(\)/);assert.match(owner,/captureMeterExpiry.restart\(\)/);
console.log('PX7 INPUT OUTPUT METER PASS: independent observed input and gain-adjusted exact replay, fail-closed');
