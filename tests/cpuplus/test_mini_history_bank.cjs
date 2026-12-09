'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'../..');
const read=name=>fs.readFileSync(path.join(root,'services/system',name),'utf8');
const Ring=new Function(read('CircularHistory.js')+'return {create,append,snapshot,clear};')();
const bankApi=new Function('Ring',read('MiniHistoryBank.js').replace(/^\.import[^\n]*\n/m,'')+
    'return {create,appendBatch,readProcess,readFavorite,readCombi};')(Ring);
const a={pid:10,startTicks:100,comm:'Brave'}, b={pid:20,startTicks:200,comm:'Brave'};
const append=(bank,live,samples,selected)=>assert.equal(
  bankApi.appendBatch(bank,live,samples,selected,bank.lastSequence+1),true);
const reused={...a,startTicks:101};
const sample=(row,n)=>({...row,values:{cpu:n,mem:n/3,io:n/7,age:n/11,combined:n/13}});
test('48/132 exact wrap parity, shared favorite aggregate and demand snapshots',()=>{
  for(const cap of [48,132]){
    const bank=bankApi.create(cap), expected=[];
    for(let n=1;n<=cap*4;n++){
      append(bank,[a,b],[sample(a,n),sample(b,n+1)],[]);
      expected.push(n/3);if(expected.length>cap)expected.shift();
    }
    assert.deepEqual(bankApi.readProcess(bank,a,'mem'),expected);
    const first=bankApi.readProcess(bank,a,'mem');first[0]=-1;
    assert.deepEqual(bankApi.readProcess(bank,a,'mem'),expected);
    assert.deepEqual(bankApi.readFavorite(bank,'BRAVE'),Array(cap).fill(100));
    assert.equal(Object.keys(bank.processes).length,2);
    assert.equal(bank.processes['10:100'].mem.slots.length,cap);
  }
});
test('late reuse, exited selection, churn and duplicate admission',()=>{
  const bank=bankApi.create(3);
  append(bank,[a,b],[sample(a,1),sample(b,2)],[]);
  append(bank,[reused,b],[sample(a,99),sample(reused,3),sample(b,4)],[a]);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[1]);
  assert.deepEqual(bankApi.readProcess(bank,reused,'cpu'),[3]);
  assert.deepEqual(bankApi.readFavorite(bank,'brave'),[2,4]);
  append(bank,[reused],[sample(reused,5),sample(reused,6)],[]);
  assert.deepEqual(bankApi.readProcess(bank,reused,'cpu'),[]);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[]);
  assert.equal(Object.keys(bank.processes).length,1);
  assert.deepEqual(bankApi.readFavorite(bank,'brave'),[]);
});
test('unavailable observation breaks only affected series and COMBI uses common tail',()=>{
  const bank=bankApi.create(48);
  append(bank,[a],[sample(a,1)],[]);
  const gap=sample(a,2);gap.values.io=null;
  append(bank,[a],[gap],[]);
  assert.deepEqual(bankApi.readProcess(bank,a,'mem'),[1/3,2/3]);
  assert.deepEqual(bankApi.readCombi(bank,a).mem,[]);
  append(bank,[a],[sample(a,3)],[]);
  const combi=bankApi.readCombi(bank,a);
  assert.deepEqual(combi.cpu,[3]);assert.deepEqual(combi.io,[3/7]);
  assert.deepEqual(combi.mem,[1]);assert.deepEqual(combi.age,[3/11]);
  append(bank,[a],[],[]);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[]);
});
test('unknown births and ambiguous live PID are not admitted',()=>{
  const bank=bankApi.create(48);
  append(bank,[a,reused,{pid:1}],[sample(a,1),sample(reused,2),sample({pid:1},3)],[]);
  assert.equal(Object.keys(bank.processes).length,0);
  assert.deepEqual(bankApi.readFavorite(bank,'brave'),[]);
});
test('fixed backing array is reused across writes; no snapshots until demand',()=>{
  let snapshots=0;
  const counted={...Ring,snapshot(b){snapshots++;return Ring.snapshot(b);}};
  const api=new Function('Ring',read('MiniHistoryBank.js').replace(/^\.import[^\n]*\n/m,'')+
      'return {create,appendBatch,readProcess};')(counted);
  const bank=api.create(48);
  api.appendBatch(bank,[a],[sample(a,1)],[],1);
  const slots=bank.processes['10:100'].cpu.slots;
  for(let i=2;i<=1000;i++)api.appendBatch(bank,[a],[sample(a,i)],[],i);
  assert.equal(bank.processes['10:100'].cpu.slots,slots);
  assert.equal(snapshots,0);
  assert.equal(api.readProcess(bank,a,'cpu').length,48);
  assert.equal(snapshots,1);
});
test('old or repeated batch cannot overwrite current state; retained gap resets on return',()=>{
  const bank=bankApi.create(3);
  assert.equal(bankApi.appendBatch(bank,[a],[sample(a,1)],[],10),true);
  assert.equal(bankApi.appendBatch(bank,[a],[sample(a,99)],[],9),false);
  assert.equal(bankApi.appendBatch(bank,[a],[sample(a,99)],[],10),false);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[1]);
  assert.equal(bankApi.appendBatch(bank,[],[],[a],11),true);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[1]);
  assert.equal(bankApi.appendBatch(bank,[a],[sample(a,3)],[],12),true);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[3]);
});

test('Hunter scalars match chronological peak and trailing sixteen mean without snapshots',()=>{
  let reads=0;
  const counted={...Ring,snapshot(b){reads++;return Ring.snapshot(b);}};
  const api=new Function('Ring',read('MiniHistoryBank.js').replace(/^\.import[^\n]*\n/m,'')+
    'return {create,appendBatch,cpuStats};')(counted);
  for(const cap of [1,16,48,132]){
    const bank=api.create(cap), expected=[];
    assert.equal(api.cpuStats(bank,a),null);
    for(let n=1;n<=cap*4;n++){
      const value=(n*17)%103;
      api.appendBatch(bank,[a],[sample(a,value)],[],n);
      expected.push(Math.min(100,value));if(expected.length>cap)expected.shift();
      const stats=api.cpuStats(bank,a),tail=expected.slice(-16);
      assert.equal(stats.peak,Math.max(...expected));
      assert.equal(stats.average,tail.reduce((x,y)=>x+y,0)/tail.length);
      assert.equal(api.cpuStats(bank,reused),null);
    }
    api.appendBatch(bank,[a],[],[],cap*4+1);
    assert.equal(api.cpuStats(bank,a),null);
  }
  assert.equal(reads,0);
});
test('explicit Favorite wrapper preserves identity across reuse, ordinary reader does not aggregate',()=>{
  const source=fs.readFileSync(path.join(root,'services/kill/TaskGraphController.qml'),'utf8');
  const from=source.indexOf('    function sourceItem('),until=source.indexOf('    // Hidden state',from);
  const readers=source.indexOf('    function miniCpuHistoryByIdentity('),end=source.indexOf('    function miniHunterHistoryForEntry(',readers);
  const readApi=new Function('rows','bank','api',
    'const circularMiniEnabled=true;'+source.slice(from,until)+
    'const sharedMiniController=null,taskRows=rows;const miniTaskLookup=buildMiniTaskLookup(rows);'+
    'const circularProcessHistory=(r,m)=>api.readProcess(bank,r,m);'+
    'const circularFavoriteHistory=id=>api.readFavorite(bank,id);'+source.slice(readers,end)+
    'return {miniCpuHistory,liveTaskForMiniGraph};');
  const bank=bankApi.create(48);
  const old={...a,_taskRecord:true,cpu:3};
  const current={...reused,comm:'different',_taskRecord:true,cpu:50};
  const other={...b,_taskRecord:true,cpu:12};
  append(bank,[old,other],[sample(old,3),sample(other,12)],[]);
  append(bank,[current,other],[sample(current,50),sample(other,13)],[old]);
  const favorite={_favoriteRecord:true,_favoriteType:'task',_favoriteKey:'task|brave',_sourceItem:old};
  const api=readApi([current,other],bank,bankApi);
  assert.equal(api.liveTaskForMiniGraph(favorite),other);
  assert.deepEqual(api.miniCpuHistory(favorite),[12,13]);
  assert.deepEqual(api.miniCpuHistory(current),[50,50]);
  assert.deepEqual(api.miniCpuHistory({...old,startTicks:999}),[]);
  const noLive=readApi([current],bank,bankApi);
  assert.deepEqual(noLive.miniCpuHistory(favorite),[12,13]);
});

test('timed observations preserve uncapped values, irregular spacing, custody and fixed slots',()=>{
  const api=new Function('Ring',read('MiniHistoryBank.js').replace(/^\.import[^\n]*\n/m,'')+
    'return {create,appendBatch,readObservations,cpuStats};')(Ring);
  const bank=api.create(3), metric='cpu.process.core';
  const timed=(row,value,start,clock='monotonic')=>({...sample(row,100),observations:{
    [metric]:{value,startUs:start,endUs:start+10,windowMs:1000,clock,quality:'derived'}}});
  const add=(s,live=[a],selected=[])=>assert.equal(api.appendBatch(bank,live,[s],selected,bank.lastSequence+1),true);
  add(timed(a,240,1000000));const slots=bank.processes['10:100'].observations[metric].slots;
  add(timed(a,180,2000000));add(timed(a,310,4500000));add(timed(a,270,5000000));
  let values=api.readObservations(bank,a,metric);
  assert.deepEqual(values.map(x=>x.value),[180,310,270]);
  assert.deepEqual(values.map(x=>x.startUs),[2000000,4500000,5000000]);
  assert.equal(bank.processes['10:100'].observations[metric].slots,slots);
  assert.equal(slots.length,3);
  values[0].value=0;assert.equal(api.readObservations(bank,a,metric)[0].value,180);
  assert.equal(api.cpuStats(bank,a).peak,100);
  add(timed(a,99,4000000));assert.deepEqual(api.readObservations(bank,a,metric),[]);
  add(timed(a,260,6000000));add(timed(a,300,7000000,'boot'));
  assert.deepEqual(api.readObservations(bank,a,metric).map(x=>[x.value,x.clock]),[[300,'boot']]);
  add(sample(a,100));assert.deepEqual(api.readObservations(bank,a,metric),[]);
  add(timed(a,240,8000000));add(timed(reused,250,9000000),[reused],[a]);
  assert.equal(api.readObservations(bank,a,metric)[0].value,240);
  assert.equal(api.readObservations(bank,reused,metric)[0].value,250);
  add(timed(a,350,10000000),[a]);
  assert.deepEqual(api.readObservations(bank,a,metric).map(x=>x.value),[350]);
});
test('actual normalizer excludes estimated CPU and unbracketed census RSS',()=>{
  const source=fs.readFileSync(path.join(root,'services/kill/TaskGraphController.qml'),'utf8');
  const begin=source.indexOf('    function normalizedMiniSample(');
  const end=source.indexOf('    function appendCircularMiniBatch(',begin);
  const normalize=new Function('hunterPresentation',source.slice(begin,end)+'return normalizedMiniSample;')({elapsedSeconds:()=>0});
  const row={...a,cpuInstant:100,cpuCorePercent:240,cpuCoreQuality:'derived',cpuRateWindowMs:1000,
    cpuReadStartUs:1000000,cpuReadEndUs:1000010,rss:1024,rssObserved:true,
    rssReadStartUs:1000020,rssReadEndUs:1000030,ioStorageRateQuality:'derived',
    ioStorageRateBytesPerSecond:4096,ioStorageRateWindowMs:1000,ioReadStartUs:1000040,ioReadEndUs:1000050};
  let o=normalize(row,false).observations;
  assert.equal(o['cpu.process.core'].value,240);
  assert.equal(o['memory.process.rss'].value,1048576);
  assert.equal(o['io.process.storage.total'].value,4096);
  o=normalize({...row,cpuCoreQuality:'estimated'},true).observations;
  assert.equal(o['cpu.process.core'],null);assert.equal(o['memory.process.rss'],null);
});

test('admission precedes normalization; stale, duplicate and ambiguous samples do no normalization work',()=>{
  const bank=bankApi.create(4);
  let calls=0;
  const normalize=row=>{calls++;return sample(row,row.raw);};
  const raw=(row,n)=>({...row,raw:n});
  assert.equal(bankApi.appendBatch(bank,[a,b],[raw(a,1),raw(b,2),raw(reused,99),null],[],1,normalize),true);
  assert.equal(calls,2);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[1]);
  assert.equal(bankApi.appendBatch(bank,[a,b],[raw(a,99)],[],1,normalize),false);
  assert.equal(calls,2);
  assert.equal(bankApi.appendBatch(bank,[a,b],[raw(a,3),raw(a,4),raw(b,5)],[],2,normalize),true);
  assert.equal(calls,3);
  assert.deepEqual(bankApi.readProcess(bank,a,'cpu'),[]);
  assert.deepEqual(bankApi.readProcess(bank,b,'cpu'),[2,5]);
  assert.equal(bankApi.appendBatch(bank,[a,reused],[raw(a,6),raw(reused,7)],[],3,normalize),true);
  assert.equal(calls,3);
});
test('streamed normalization preserves eager path state over churn and wrap',()=>{
  const eager=bankApi.create(48),lazy=bankApi.create(48);
  for(let n=1;n<=200;n++){
    const live=n%7===0?[reused,b]:[a,b];
    const raw=live.map((row,i)=>({...row,raw:n+i}));
    if(n%11===0)raw.push({...raw[0]});
    const normalize=row=>sample(row,row.raw);
    const selected=n%7===0?[a]:[];
    assert.equal(bankApi.appendBatch(eager,live,raw.map(normalize),selected,n),true);
    assert.equal(bankApi.appendBatch(lazy,live,raw,selected,n,normalize),true);
    assert.deepEqual(lazy,eager);
  }
});
