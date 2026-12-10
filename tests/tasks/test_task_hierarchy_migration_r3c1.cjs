"use strict";
const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),crypto=require("node:crypto");
const {migrate,encode,decode,rollback}=require("./fixtures/TaskHierarchyMigrationR3c1.cjs");
const {mutate}=require("./fixtures/TaskHierarchyLifecycleR3b3.cjs");
function policy(path){const c=vm.createContext({});vm.runInContext(fs.readFileSync(path,"utf8").replace(/^\.pragma library\s*$/m,""),c);return c;}
const legacy=policy("services/hub/ApolloHubTodoPolicy.js"),strict=policy("services/projects/UnifiedProjectModelV2.js");
const now=1800000000000;
const baseTask={id:"t1",title:"Existing task ✦",done:true,createdAtMs:now,updatedAtMs:now};
const v1=()=>({version:1,nextId:2,tasks:[{...baseTask}]});
const v2=()=>({version:2,nextId:2,tasks:[{...baseTask,priority:"high",description:"Text",dueDate:"2026-12-10"}]});
const v3=()=>({version:3,nextId:4,nextProjectId:2,projects:[{id:"p1",name:"Work",createdAtMs:now,updatedAtMs:now}],tasks:[{...v2().tasks[0],projectId:"p1",noteOrigin:{noteId:"n1",title:"Original",occurrence:1}},{...v2().tasks[0],id:"t2",done:false,projectId:null},{...v2().tasks[0],id:"t3",projectId:"p1"}]});
const plan=raw=>migrate(raw,legacy,strict);
const json=x=>JSON.stringify(x);
const plain=x=>JSON.parse(json(x));
test("v1/v2/v3 normalize without losing existing fields or IDs",()=>{
 for(const source of [v1(),v2(),v3()]){
  const raw=json(source),r=plan(raw);
  assert.equal(r.ok,true,r.reason);assert.equal(r.writeReady,false);assert.equal(r.migrationPerformed,false);
  assert.deepEqual(r.envelope.state.document,plain(legacy.parse(raw).document));
  assert.equal(r.envelope.state.buckets.length,0);
  assert.equal(r.envelope.state.placements.length,source.tasks.length);
  assert.equal(r.envelope.state.revision,0);
 }
});
test("v3 provenance and per-project original sibling order preserved",()=>{
 const source=v3(),r=plan(json(source));
 assert.equal(r.ok,true,r.reason);
 assert.deepEqual(r.envelope.state.document.tasks[0].noteOrigin,source.tasks[0].noteOrigin);
 assert.deepEqual(r.envelope.state.placements,[{id:"t1",parentId:null,position:0},{id:"t2",parentId:null,position:0},{id:"t3",parentId:null,position:1}]);
});
test("candidate round-trip after bucket and subtask mutation preserves full state",()=>{
 const original=plan(json(v3())).envelope;
 const a=mutate(original.state,{action:"createBucket",projectId:"p1",parentId:null,position:1,title:"New bucket",expectedRevision:0},legacy);
 assert.equal(a.ok,true,a.reason);
 const b=mutate(a.candidate,{action:"addFirstSubtask",id:"t1",title:"Child",nowMs:now+1,confirmed:true,expectedRevision:1},legacy);
 assert.equal(b.ok,true,b.reason);
 const env=plain({...original,state:b.candidate}),encoded=encode(env,legacy);
 assert.equal(encoded.ok,true,encoded.reason);
 const read=decode(encoded.raw,legacy,strict);
 assert.equal(read.ok,true,read.reason);
 assert.deepEqual(read.envelope,env);
 assert.equal(read.writeReady,false);
});
test("malformed, duplicate keys and unknown fields refused rather than dropped",()=>{
 for(const raw of ["{", '{"version":1,"version":1,"nextId":1,"tasks":[]}', '{"version":1,"versi\\u006fn":1,"nextId":1,"tasks":[]}'])
  assert.equal(plan(raw).ok,false);
 let s=v3();s.tasks[0].parentId="t2";assert.equal(plan(json(s)).reason,"UNKNOWN_TASK_FIELDS");
 s=v3();s.tasks[0].noteOrigin.extra=true;assert.equal(plan(json(s)).reason,"UNKNOWN_ORIGIN_FIELDS");
 s=v3();s.projects[0].extra=true;assert.equal(plan(json(s)).reason,"UNKNOWN_PROJECT_FIELDS");
 s=v3();s.version=4;assert.equal(plan(json(s)).reason,"UNSUPPORTED_SOURCE");
});
test("checksum and semantic validation reject changed payload",()=>{
 const env=plan(json(v3())).envelope,encoded=encode(env,legacy);
 assert.equal(encoded.ok,true,encoded.reason);
 const wrapper=JSON.parse(encoded.raw);wrapper.payload+=" ";
 assert.equal(decode(json(wrapper),legacy,strict).reason,"DIGEST_MISMATCH");
 env.state.placements[0].parentId="missing";
 assert.equal(encode(env,legacy).reason,"INVALID_CANDIDATE");
 const payload=json(env),digest=crypto.createHash("sha256").update(payload).digest("hex");
 assert.equal(decode(json({digest,payload}),legacy,strict).reason,"INVALID_CANDIDATE");
});
test("unknown candidate record fields are not silently normalized",()=>{
 const env=plan(json(v3())).envelope;
 env.state.document.tasks[0].unrecognized=true;
 assert.equal(encode(env,legacy).reason,"UNKNOWN_RECORD_FIELDS");
});
test("rollback restores exact original formatting only for unchanged baseline",()=>{
 const raw=JSON.stringify(v3(),null,2)+"\n",env=plan(raw).envelope;
 const good=rollback(env,raw,legacy,strict);
 assert.equal(good.ok,true);assert.equal(good.originalRaw,raw);assert.equal(good.rollbackPerformed,false);
 assert.equal(rollback(env,json(v3()),legacy,strict).reason,"SOURCE_MISMATCH");
 const changed=plain(env);changed.state.revision++;
 assert.equal(rollback(changed,raw,legacy,strict).reason,"CHANGED_CANDIDATE_REVIEW");
 const changedContent=plain(env);changedContent.state.document.tasks[0].title="Changed";
 assert.equal(rollback(changedContent,raw,legacy,strict).reason,"CHANGED_CANDIDATE_REVIEW");
});
