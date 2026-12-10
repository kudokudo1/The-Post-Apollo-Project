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

test('mini observation flags distinguish zero, missing, first rate and gaps',()=>{
  let now=1000;
  const parse=new Function('Date','let miniCpuSamples={},miniIoSamples={};'+
      extract(source,'parseMiniProbe','resetDetailProbe')+'return parseMiniProbe;')({now:()=>now});
  const sample={pid:50,startTicks:100,ticks:100,tickRate:100,read:0,write:0,rss:0,mem:0};
  const read=s=>{const row=parse(JSON.stringify([s]))[0];now+=1000;return row;};
  let row=read(sample);
  assert.equal(row.rssObserved,true);assert.equal(row.memObserved,true);assert.equal(row.ioRateObserved,false);
  row=read(sample);assert.equal(row.ioRateObserved,true);assert.equal(row.ioRate,0);
  row=read({...sample,read:null,rss:null,mem:null});
  assert.equal(row.ioRateObserved,false);assert.equal(row.rssObserved,false);assert.equal(row.memObserved,false);
  row=read({...sample,read:100,write:20});assert.equal(row.ioRateObserved,false);
  row=read({...sample,read:120,write:30});assert.equal(row.ioRateObserved,true);assert.equal(row.ioRate,30);
  row=read({...sample,read:1,write:30});assert.equal(row.ioRateObserved,false);
});
test('census rate caches do not mix process births or unknown birth',()=>{
  let now=1000;
  const parse=new Function('Date','let snapshotCpuSamples={},snapshotIoSamples={};'+
      extract(source,'parseSnapshot','miniProbeScript')+'return parseSnapshot;')({now:()=>now});
  const read=(birth,ticks,rb,wb)=>{
    const row=parse('100 '+ticks+' '+rb+' '+wb+' 50:'+birth+' 1 user S ? 7 1 1024 2048 1 00:05 fixture fixture')[0];
    now+=1000;return row;
  };
  assert.equal(read(100,100,100,50).cpuInstant,7);
  let row=read(100,120,140,60);assert.equal(row.cpuInstant,20);assert.equal(row.ioRate,50);
  row=read(101,150,1000,500);assert.equal(row.cpuInstant,7);assert.equal(row.ioRate,0);
  read(0,100,100,50);row=read(0,120,140,60);
  assert.equal(row.cpuInstant,7);assert.equal(row.ioRate,0);
});

test('acquisition tickets preserve launch order and invalidate old mode epochs',()=>{
  const begin=source.indexOf('    function issueHistoryTicket(');
  const end=source.indexOf('    property bool detailProbeLoading:',begin);
  assert.ok(begin>=0 && end>begin);
  const ticket=new Function('let historyRequestSequence=0,historyEpoch=0;'+
      source.slice(begin,end)+'return {issueHistoryTicket,historyTicketCurrent,advance:()=>{historyEpoch+=1}};')();
  const first=ticket.issueHistoryTicket('snapshot'), second=ticket.issueHistoryTicket('mini');
  assert.equal(first.sequence,1);assert.equal(second.sequence,2);
  assert.equal(ticket.historyTicketCurrent(first,'mini'),false);
  assert.equal(ticket.historyTicketCurrent(second,'mini'),true);
  ticket.advance();
  assert.equal(ticket.historyTicketCurrent(second,'mini'),false);
  const third=ticket.issueHistoryTicket('mini');
  assert.equal(third.sequence,3);assert.equal(ticket.historyTicketCurrent(third,'mini'),true);
  assert.equal(ticket.historyTicketCurrent(null,'mini'),false);
});


test('census requires producer success marker and does not mistake partial output for success',()=>{
  const start=source.indexOf('    function snapshotOutputComplete(');
  const end=source.indexOf('    function parseSnapshot(',start);
  assert.ok(start>=0&&end>start);
  const complete=new Function(source.slice(start,end)+'return snapshotOutputComplete;')();
  const marker='__POST_APOLLO_CENSUS_COMPLETE__';
  assert.equal(complete(''),false);
  assert.equal(complete('100 120 0 0 50:100 1 user S ? 7 1 1024 2048 1 00:05 fixture'),false);
  assert.equal(complete(marker+'\npartial'),false);
  assert.equal(complete('row\n'+marker+'\n'),true);
  // Exercise the actual producer command with a controlled failing ps.
  const begin=source.indexOf('    function snapshotCensusScript()');
  const finish=source.indexOf('    function snapshotOutputComplete(',begin);
  const script=new Function(source.slice(begin,finish)+'return snapshotCensusScript();')();
  const dir=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'census-failure-'));
  try {
    const ps=path.join(dir,'ps');
    fs.writeFileSync(ps,'#!/bin/sh\nprintf "%s\\n" "999999999 1 user S ? 0 0 0 0 1 00:00 fixture fixture"\nexit 1\n',{mode:0o700});
    const run=spawnSync('/usr/bin/python3',['-c',script],{encoding:'utf8',timeout:10000,env:{...process.env,PATH:dir+':'+process.env.PATH}});
    assert.notEqual(run.status,0);
    assert.equal(complete(run.stdout),false);
    fs.writeFileSync(ps,'#!/bin/sh\nprintf "%s\\n" "999999999 1 user S ? 0 0 0 0 1 00:00 fixture fixture"\nexit 0\n',{mode:0o700});
    const ok=spawnSync('/usr/bin/python3',['-c',script],{encoding:'utf8',timeout:10000,env:{...process.env,PATH:dir+':'+process.env.PATH}});
    assert.equal(ok.status,0,ok.stderr);assert.equal(complete(ok.stdout),true);
    assert.match(ok.stdout,/^-?@[^ ]+ \d+ - - - 999999999:0 1 user/m);
  } finally {fs.rmSync(dir,{recursive:true,force:true});}
});
test('census IO availability resets across denied observations and counter resets',()=>{
  let now=1000;
  const parse=new Function('Date','let snapshotCpuSamples={},snapshotIoSamples={};'+
      extract(source,'parseSnapshot','miniProbeScript')+'return parseSnapshot;')({now:()=>now});
  const row=(rb,wb,ticks=100)=>{
    const out=parse('100 '+ticks+' '+rb+' '+wb+' 50:100 1 user S ? 7 1 1024 2048 1 00:05 fixture fixture')[0];
    now+=1000;return out;
  };
  assert.equal(row(0,0).ioRateObserved,false);
  assert.equal(row(0,0).ioRateObserved,true);
  assert.equal(row('-',0).ioRateObserved,false);
  assert.equal(row(10,10).ioRateObserved,false);
  assert.equal(row(20,30).ioRate,30);
  assert.equal(row(1,30).ioRateObserved,false);
  assert.equal(row(1,30,'-').cpuInstant,7);
  assert.equal(row(1,30,200).cpuInstant,7);
});

test('settlement waits for exit and both streams in every arrival order',()=>{
  const start=source.indexOf('    function newAcquisitionSettlement(');
  const end=source.indexOf('    function acceptSnapshotEvent(',start);
  assert.ok(start>=0&&end>start);
  const api=new Function(source.slice(start,end)+'return {newAcquisitionSettlement,recordAcquisitionEvent,acquisitionSucceeded};')();
  const events=[['stdout','[]',0],['stderr','',0],['exit',0,0]];
  for(const order of [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]){
    const state=api.newAcquisitionSettlement();
    for(let i=0;i<3;i++)assert.equal(api.recordAcquisitionEvent(state,...events[order[i]]),i===2);
    assert.equal(api.acquisitionSucceeded(state),true);
    assert.equal(api.recordAcquisitionEvent(state,'stdout','other',0),false);
    assert.equal(state.stdout,'[]');
  }
  for(const [code,status,stderr] of [[1,0,''],[0,1,''],[0,0,'error']]){
    const state=api.newAcquisitionSettlement();
    api.recordAcquisitionEvent(state,'stdout','[]',0);
    api.recordAcquisitionEvent(state,'stderr',stderr,0);
    assert.equal(api.recordAcquisitionEvent(state,'exit',code,status),true);
    assert.equal(api.acquisitionSucceeded(state),false);
  }
  const incomplete=api.newAcquisitionSettlement();
  api.recordAcquisitionEvent(incomplete,'exit',0,0);
  api.recordAcquisitionEvent(incomplete,'stdout','[]',0);
  assert.equal(api.acquisitionSucceeded(incomplete),false);
});
test('actual completion handlers do not publish failed or malformed acquisitions',()=>{
  const start=source.indexOf('    function newAcquisitionSettlement(');
  const end=source.indexOf('    // Expiry revokes publication',start);
  const demand=source.slice(source.indexOf('    function miniDemandCurrent('),source.indexOf('    // Tickets are issued at launch'));
  const accounting=source.slice(source.indexOf('    function accountAttempt('),start);
  const code=demand+accounting+source.slice(start,end);
  const make=new Function('let miniCollectionAllowed=true,miniDemandEpoch=0,miniLaunchDemandEpoch=0;let snapshotSettlement=null,miniSettlement=null,snapshotStreamsPending=0,miniStreamsPending=0,snapshotLoading=true,miniProbeLoading=true,snapshotError="",miniProbeError="",historyMode="legacy",miniHistoryTicket=null;'+
    'const init=()=>({attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0});const acquisitionCounts={snapshot:init(),mini:init(),detail:init()};let snapshots=0,minis=0;const finishSnapshotAcquisition=()=>{snapshots++};const beginCompletionProbe=()=>null,endCompletionProbe=()=>{},miniProbeReady=()=>{minis++},parseMiniProbe=x=>x;'+code+
    'return {start(){accountAttempt("snapshot");accountAttempt("mini");snapshotSettlement=newAcquisitionSettlement();miniSettlement=newAcquisitionSettlement();miniLaunchDemandEpoch=miniDemandEpoch;snapshotLoading=miniProbeLoading=true;},revoke(){miniDemandEpoch++;miniCollectionAllowed=false;},resume(){miniDemandEpoch++;miniCollectionAllowed=true;},acceptSnapshotEvent,acceptMiniEvent,counts:acquisitionCountReport,state:()=>({snapshots,minis,snapshotLoading,miniProbeLoading,snapshotError,miniProbeError})};');
  const api=make();
  api.start();api.acceptSnapshotEvent('stdout','partial',0);api.acceptSnapshotEvent('stderr','',0);
  assert.equal(api.state().snapshots,0);assert.equal(api.state().snapshotLoading,true);
  api.acceptSnapshotEvent('exit',1,0);
  assert.equal(api.state().snapshots,0);assert.equal(api.state().snapshotLoading,false);
  api.acceptMiniEvent('stdout','[]',0);api.acceptMiniEvent('exit',1,0);api.acceptMiniEvent('stderr','',0);
  assert.equal(api.state().minis,0);assert.equal(api.state().miniProbeLoading,false);
  api.start();api.acceptMiniEvent('exit',0,0);api.acceptMiniEvent('stderr','',0);api.acceptMiniEvent('stdout','broken',0);
  assert.equal(api.state().minis,0);assert.equal(api.state().miniProbeError,'Mini acquisition invalid');
  api.start();api.acceptMiniEvent('stderr','',0);api.acceptMiniEvent('stdout','[]',0);api.acceptMiniEvent('exit',0,0);
  assert.equal(api.state().minis,1);assert.equal(api.state().miniProbeLoading,false);
  api.acceptSnapshotEvent('exit',0,0);api.acceptSnapshotEvent('stderr','',0);api.acceptSnapshotEvent('stdout','complete',0);
  assert.equal(api.state().snapshots,1);assert.equal(api.state().snapshotLoading,false);
  api.start();api.revoke();api.resume();api.acceptMiniEvent('stdout','[]',0);api.acceptMiniEvent('stderr','',0);api.acceptMiniEvent('exit',0,0);
  assert.equal(api.state().minis,1);assert.equal(api.state().miniProbeLoading,false);
  api.start();api.acceptMiniEvent('stdout','[]',0);api.acceptMiniEvent('stderr','',0);api.acceptMiniEvent('exit',0,0);
  assert.equal(api.state().minis,2);
  assert.equal(api.counts().mini.attempts,5);
  assert.equal(api.counts().mini.settled,5);
  assert.equal(api.counts().mini.failed,1);
  assert.equal(api.counts().mini.successful,4);
  assert.equal(api.counts().snapshot.failed,1);
  assert.equal(api.counts().snapshot.successful,1);
});

test('expired acquisitions cannot publish even after a successful drain',()=>{
  const start=source.indexOf('    function newAcquisitionSettlement(');
  const end=source.indexOf('    function acceptSnapshotEvent(',start);
  const api=new Function(source.slice(start,end)+'return {newAcquisitionSettlement,recordAcquisitionEvent,markAcquisitionExpired,acquisitionSucceeded};')();
  const state=api.newAcquisitionSettlement();
  assert.equal(api.recordAcquisitionEvent(state,'stdout','[]',0),false);
  assert.equal(api.markAcquisitionExpired(state),true);
  assert.equal(api.markAcquisitionExpired(state),false);
  assert.equal(api.recordAcquisitionEvent(state,'exit',0,0),false);
  assert.equal(api.acquisitionSucceeded(state),false);
  assert.equal(api.recordAcquisitionEvent(state,'stderr','',0),true);
  assert.equal(api.acquisitionSucceeded(state),false);
  assert.equal(api.markAcquisitionExpired(state),false);
  assert.equal(api.markAcquisitionExpired(null),false);
});

test('uncapped CPU candidate preserves multicore delta without altering legacy policy input',()=>{
  let now=1000;
  const mini=new Function('Date','let miniCpuSamples={},miniIoSamples={};'+
    extract(source,'parseMiniProbe','resetDetailProbe')+'return parseMiniProbe;')({now:()=>now});
  const sample={pid:50,startTicks:100,ticks:100,tickRate:100,fallbackCpu:7};
  let row=mini([sample])[0];
  assert.equal(row.cpuCorePercent,null);assert.equal(row.cpuCoreQuality,'warming');
  now+=1000;row=mini([{...sample,ticks:340}])[0];
  assert.equal(row.cpuCorePercent,240);assert.equal(row.cpuInstant,100);
  assert.equal(row.cpuCoreBasis,'parse-clock-delta');assert.equal(row.cpuRateWindowMs,1000);
  assert.equal(row.cpuTicks,340);assert.equal(row.cpuTickRate,100);
  const census=new Function('Date','let snapshotCpuSamples={},snapshotIoSamples={};'+
    extract(source,'parseSnapshot','miniProbeScript')+'return parseSnapshot;')({now:()=>now});
  const read=ticks=>census('100 '+ticks+' 0 0 50:100 1 user S ? 140 1 1024 2048 1 00:05 fixture fixture')[0];
  row=read(100);assert.equal(row.cpuCorePercent,140);assert.equal(row.cpuCoreBasis,'lifetime-ps');
  now+=1000;row=read(340);assert.equal(row.cpuCorePercent,240);assert.equal(row.cpuInstant,100);
  assert.equal(row.cpuRateWindowMs,1000);assert.equal(row.cpuCoreQuality,'estimated');
});

test('source-clock CPU and storage rates ignore parse delay and wall clock changes',()=>{
  let now=1000;
  const parse=new Function('Date','let miniCpuSamples={},miniIoSamples={};'+
    extract(source,'parseMiniProbe','resetDetailProbe')+'return parseMiniProbe;')({now:()=>now});
  const item=(us,ticks,read=0)=>({pid:50,startTicks:100,ticks,tickRate:100,read,write:0,rss:1024,
    cpuReadStartUs:us,cpuReadEndUs:us+20,rssReadStartUs:us+30,rssReadEndUs:us+50,
    ioReadStartUs:us+60,ioReadEndUs:us+80});
  let row=parse([item(1000000,100)])[0];
  assert.equal(row.cpuCoreQuality,'warming');
  now+=9000;row=parse([item(2000000,340,4096)])[0];
  assert.equal(row.cpuCorePercent,240);assert.equal(row.cpuRateWindowMs,1000);
  assert.equal(row.cpuCoreQuality,'derived');assert.equal(row.cpuCoreBasis,'monotonic-read-midpoint');
  assert.equal(row.ioStorageRateBytesPerSecond,4096);assert.equal(row.ioStorageRateWindowMs,1000);
  assert.equal(row.rssReadStartUs,2000030);
  now-=15000;row=parse([item(3000000,440,8192)])[0];
  assert.equal(row.cpuCorePercent,100);assert.equal(row.ioStorageRateBytesPerSecond,4096);
  row=parse([{...item(4000000,540,9000),ticks:null,read:null}])[0];
  assert.equal(row.cpuCoreQuality,'unavailable');assert.equal(row.ioStorageRateQuality,'unavailable');
  row=parse([item(5000000,640,10000)])[0];
  assert.equal(row.cpuCorePercent,null);assert.equal(row.ioStorageRateBytesPerSecond,null);
  row=parse([item(6000000,740,11000)])[0];assert.equal(row.cpuCorePercent,100);
  row=parse([item(5500000,840,12000)])[0];assert.equal(row.cpuCorePercent,null);
  row=parse([{pid:50,startTicks:100,ticks:940,tickRate:100}])[0];
  assert.equal(row.cpuCorePercent,null);
  now+=1000;row=parse([{pid:50,startTicks:100,ticks:1040,tickRate:100}])[0];
  assert.equal(row.cpuCorePercent,100);assert.equal(row.cpuCoreQuality,'estimated');
});

test('census boot clock uses source windows and preserves legacy fields',()=>{
  let now=1000;
  const parse=new Function('Date','let snapshotCpuSamples={},snapshotIoSamples={};'+
    extract(source,'parseSnapshot','miniProbeScript')+'return parseSnapshot;')({now:()=>now});
  const read=(clock,ticks,io)=>parse(clock+' 100 '+ticks+' '+io+' 0 50:100 1 user S ? 7 1 1024 2048 1 00:05 fixture fixture')[0];
  assert.equal(read('@10.00:10.01:10.02:10.03',100,0).cpuCoreQuality,'warming');
  now+=9000;
  let row=read('@11.00:11.01:11.02:11.03',340,4096);
  assert.equal(row.cpuCorePercent,240);assert.equal(row.cpuRateWindowMs,1000);
  assert.equal(row.cpuCoreBasis,'boot-clock-read-midpoint');
  assert.equal(row.ioStorageRateBytesPerSecond,4096);
  row=read('@-:-:-:-',440,8192);assert.equal(row.cpuCoreQuality,'unavailable');
  assert.equal(read('@13.00:13.01:13.02:13.03',540,12288).cpuCorePercent,null);
});
test('detail boot clock respects birth, source windows and missing observations',()=>{
  let now=1000;
  const a=source.indexOf('    function parseDetailProbe('),b=source.indexOf('    Process {',a);
  const parse=new Function('Date','let detailProbeGeneration=2,detailProbeActiveGeneration=2,detailProbePid=50,detailProbeLastTicks=-1,detailProbeLastIoBytes=-1,detailProbeLastMs=0,detailSourceBaseline=null,detailProbeRequest={pid:50,startTicks:100,fallbackCpu:7};'+source.slice(a,b)+'return parseDetailProbe;')({now:()=>now});
  const read=(clock,ticks,io,birth=100)=>parse('50 '+ticks+' 1024 100000 100 8 '+io+' '+birth+' 1000 2 0 0 0-7 '+clock);
  assert.equal(read('10.00 10.01 10.02 10.03 10.04 10.05',100,0).cpuCoreQuality,'warming');
  now+=9000;let row=read('11.00 11.01 11.02 11.03 11.04 11.05',340,4096);
  assert.equal(row.cpuCorePercent,240);assert.equal(row.ioStorageRateBytesPerSecond,4096);
  assert.equal(row.rssReadStartBootCs,1102);assert.equal(row.cpuRateWindowMs,1000);
  assert.equal(read('12.00 12.01 12.02 12.03 12.04 12.05',440,8192,101),null);
  row=read('- - - - - -',440,8192);assert.equal(row.cpuCoreQuality,'unavailable');
  assert.equal(read('13.00 13.01 13.02 13.03 13.04 13.05',540,12288).cpuCorePercent,null);
});

test('out-of-order source timestamps cannot seed subsequent rates',()=>{
  let now=1000;
  const parse=new Function('Date','let miniCpuSamples={},miniIoSamples={};'+
    extract(source,'parseMiniProbe','resetDetailProbe')+'return parseMiniProbe;')({now:()=>now});
  const sample=(us,ticks,read)=>({pid:50,startTicks:100,ticks,tickRate:100,read,write:0,
    cpuReadStartUs:us,cpuReadEndUs:us+20,ioReadStartUs:us+30,ioReadEndUs:us+40});
  const read=(us,ticks,io)=>{now+=1000;return parse([sample(us,ticks,io)])[0];};
  read(1000000,100,0);assert.equal(read(2000000,200,1000).cpuCorePercent,100);
  assert.equal(read(1500000,150,500).cpuCorePercent,null);
  let row=read(3000000,300,2000);assert.equal(row.cpuCorePercent,null);
  assert.equal(row.ioStorageRateBytesPerSecond,null);
  row=read(4000000,400,3000);assert.equal(row.cpuCorePercent,100);
  assert.equal(row.ioStorageRateBytesPerSecond,1000);
  const census=new Function('Date','let snapshotCpuSamples={},snapshotIoSamples={};'+
    extract(source,'parseSnapshot','miniProbeScript')+'return parseSnapshot;')({now:()=>now});
  const c=(clock,ticks,io)=>census(clock+' 100 '+ticks+' '+io+' 0 50:100 1 user S ? 7 1 1024 2048 1 00:05 fixture fixture')[0];
  c('@10.00:10.01:10.02:10.03',100,0);
  assert.equal(c('@11.00:11.01:11.02:11.03',200,1000).cpuCorePercent,100);
  assert.equal(c('@10.50:10.51:10.52:10.53',150,500).cpuCorePercent,null);
  row=c('@12.00:12.01:12.02:12.03',300,2000);
  assert.equal(row.cpuCorePercent,null);assert.equal(row.ioStorageRateBytesPerSecond,null);
  row=c('@13.00:13.01:13.02:13.03',400,3000);assert.equal(row.cpuCorePercent,100);
  assert.equal(row.ioStorageRateBytesPerSecond,1000);
});
