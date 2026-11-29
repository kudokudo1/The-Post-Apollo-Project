'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {spawnSync}=require('node:child_process');
const root=path.resolve(__dirname,'../..');
const source=fs.readFileSync(path.join(root,'services/system/ProcessTelemetry.qml'),'utf8');
const store=fs.readFileSync(path.join(root,'services/kill/KillStore.qml'),'utf8');
function extract(text,name,next){
  const a=text.indexOf('    function '+name+'('), b=text.indexOf('    function '+next+'(',a+1);
  assert.ok(a>=0 && b>a);return text.slice(a,b);
}
const script=new Function(extract(source,'miniProbeScript','refreshMiniProbe')+'return miniProbeScript();')();
const request=new Function(extract(store,'miniRequestForRows','refreshMiniProbe')+'return miniRequestForRows;')();
test('request carries a verified birth and omits invalid birth',()=>{
  const rows=request([{pid:12,startTicks:90,comm:'x',cpu:4},{pid:13,startTicks:0}]);
  assert.equal(rows[0].startTicks,90);assert.equal(rows[1].startTicks,undefined);
});
test('actual disposable Linux acquisition rejects stale or missing birth',()=>{
  const raw=fs.readFileSync('/proc/'+process.pid+'/stat','utf8');
  const birth=Number(raw.slice(raw.lastIndexOf(')')+2).trim().split(/\s+/)[19]);
  assert.ok(Number.isSafeInteger(birth)&&birth>0);
  const rows=[{pid:process.pid,startTicks:birth,comm:'fixture',fallbackCpu:2},
    {pid:process.pid,startTicks:birth+1,comm:'stale'},{pid:process.pid,comm:'unknown'}];
  const run=spawnSync('python3',['-c',script,JSON.stringify(rows)],{encoding:'utf8',timeout:10000});
  assert.equal(run.status,0,run.stderr);const output=JSON.parse(run.stdout);
  assert.equal(output.length,1);assert.equal(output[0].startTicks,birth);
  assert.equal(output[0].comm,'fixture');assert.equal(output[0].pid,process.pid);
});
test('rate deltas stay within one birth and reject unknown identity',()=>{
  let now=1000;
  const parse=new Function('Date','let miniCpuSamples={},miniIoSamples={};'+
      extract(source,'parseMiniProbe','resetDetailProbe')+'return parseMiniProbe;')({now:()=>now});
  const sample={pid:50,startTicks:100,ticks:100,tickRate:100,read:100,write:50,fallbackCpu:7};
  const read=s=>parse(JSON.stringify([s]));
  assert.equal(read(sample)[0].cpuInstant,7);
  now+=1000;let row=read({...sample,ticks:120,read:140,write:60})[0];
  assert.equal(row.cpuInstant,20);assert.equal(row.ioRate,50);assert.equal(row.startTicks,100);
  now+=1000;row=read({...sample,startTicks:101,ticks:150,read:1000})[0];
  assert.equal(row.cpuInstant,7);assert.equal(row.ioRate,0);assert.equal(row.startTicks,101);
  assert.deepEqual(read({...sample,startTicks:0}),[]);
  assert.deepEqual(read({...sample,startTicks:undefined}),[]);
});
