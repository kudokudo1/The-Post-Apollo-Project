"use strict";
const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),cp=require("node:child_process");
const dir=path.resolve(__dirname,"../../services/system");
const read=n=>fs.readFileSync(path.join(dir,n),"utf8");
const Ring=new Function(read("CircularHistory.js")+"\nreturn {create,append,snapshot};")();
const History=new Function("Ring",read("SystemObservationHistory.js").replace(/^\.import[^\n]*\n/m,"")+"\nreturn {create,append,snapshot};")(Ring);
const R=new Function("History",read("BaselineObservationReceiver.js").replace(/^\.import[^\n]*\n/m,"")+"\nreturn {create,begin,revoke,receive,exited,drained,snapshot};")(History);
const row=(n)=>JSON.stringify({schema:1,clock:"monotonic",sequence:n,startMs:n*1000,atMs:n*1000+1,
memory:{memoryPercent:80,availableBytes:1234,swapPercent:null,swapActive:false},
rates:{cpuPercent:20,taskCreationsPerSecond:38,pressurePercent:{cpu:{some:4},memory:{some:2,full:1},io:{some:3,full:0}}},
collectorCpuMs:.4,collectorWallMs:.3})+"\n";
test("fragments, wrapping, baseline columns and unchanged legacy profile",()=>{
 const o=R.create(2,1500),t=R.begin(o,3);
 assert.equal(R.begin(o,2),null);
 const text=row(1)+row(2)+row(3);
 for(let i=0;i<text.length;i+=17)assert.equal(R.receive(o,t,text.slice(i,i+17)),true);
 assert.equal(Object.keys(o.bank.rings).length,19);
 assert.equal(Object.keys(History.create(2,1500).rings).length,11);
 const rows=R.snapshot(o);
 assert.deepEqual(rows.map(r=>r.sequence),[2,3]);
 assert.equal(rows[0].values.taskCreationsPerSecond,38);
 assert.equal(rows[0].values.swapActive,0);
 assert.equal(rows[0].values.swapPercent,null);
 assert.equal(rows[0].values.ioFullPercent,0);
 assert.equal(rows[0].values.rootStoragePercent,null);
 R.exited(o,t,0);assert.equal(R.begin(o,1),null);
 R.drained(o,t);assert.equal(o.phase,"complete");
 const next=R.begin(o,1);assert.notEqual(next,t);
 assert.equal(R.receive(o,t,row(1)),false);
 assert.equal(R.snapshot(o).length,0);
});
test("protocol failure revokes publication and holds custody in either event order",()=>{
 for(const bad of ["x".repeat(2049),"{bad}\n",row(2),row(1)+row(1)]){
  const o=R.create(3,1500),t=R.begin(o,3);
  assert.equal(R.receive(o,t,bad),false);
  assert.equal(o.phase,"stopping");
  assert.equal(o.buffer,"");
  assert.equal(R.receive(o,t,row(1)),false);
  R.drained(o,t);assert.equal(R.begin(o,1),null);
  R.exited(o,t,1);assert.equal(o.phase,"stopped");
  assert.equal(o.reason,"protocol");
 }
});
test("operator stop, partial EOF and incomplete normal exit",()=>{
 for(const mode of ["operator","partial","incomplete"]){
  const o=R.create(3,1500),t=R.begin(o,3);
  R.receive(o,t,row(1));
  if(mode==="operator")R.revoke(o,t,"operator");
  if(mode==="partial")R.receive(o,t,"{");
  R.drained(o,t);R.exited(o,t,0);
  assert.equal(o.phase,"stopped");
  assert.equal(o.reason,mode==="partial"?"protocol":mode);
  assert.equal(R.snapshot(o).length,1);
 }
});
test("real persistent worker streams directly into bounded history",async()=>{
 const o=R.create(3,1000),t=R.begin(o,6);
 const child=cp.spawn("python3",["-B",path.join(dir,"baseline_worker.py"),"--count","6","--interval-ms","100","--max-gap-ms","1000"],
 {env:{...process.env,POST_APOLLO_BASELINE_PILOT:"DISPOSABLE_ONLY"},stdio:["pipe","pipe","pipe"]});
 let err="",bad=false;
 child.stdout.setEncoding("utf8");
 child.stdout.on("data",chunk=>{if(!R.receive(o,t,chunk)){bad=true;child.kill();}});
 child.stderr.on("data",chunk=>{err+=chunk.toString().slice(0,1024);});
 child.stdout.on("end",()=>R.drained(o,t));
 const timer=setTimeout(()=>child.kill("SIGKILL"),5000);
 try{
  const code=await new Promise((resolve,reject)=>{child.on("error",reject);child.on("close",resolve);});
  R.exited(o,t,code);
  assert.equal(code,0,err);assert.equal(bad,false);assert.equal(o.phase,"complete");
  assert.equal(o.received,6);
  const rows=R.snapshot(o);assert.deepEqual(rows.map(r=>r.sequence),[4,5,6]);
  assert.ok(rows.every(r=>Number.isFinite(r.values.memoryPercent)));
  assert.ok(rows.every(r=>Number.isFinite(r.values.taskCreationsPerSecond)));
 }finally{clearTimeout(timer);child.stdin.destroy();}
});
