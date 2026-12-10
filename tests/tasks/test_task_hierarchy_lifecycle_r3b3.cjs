"use strict";
const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const {mutate}=require("./fixtures/TaskHierarchyLifecycleR3b3.cjs");
const {project}=require("./fixtures/TaskBucketsR3b2.cjs");
const legacy=vm.createContext({});
vm.runInContext(fs.readFileSync("services/hub/ApolloHubTodoPolicy.js","utf8").replace(/^\.pragma library\s*$/m,""),legacy);
const now=1800000000000;
const task=(i,done=false,projectId="p1")=>({id:"t"+i,title:"Task "+i,done,projectId,priority:"none",description:"",dueDate:null,createdAtMs:now,updatedAtMs:now});
const p=(id,parentId,position)=>({id,parentId,position});
const base=()=>({revision:4,nextBucketId:3,document:{version:3,nextId:4,nextProjectId:3,projects:[1,2].map(i=>({id:"p"+i,name:"Project "+i,createdAtMs:now,updatedAtMs:now})),tasks:[task(1,true),task(2),task(3,false,"p2")]},buckets:[{id:"b1",projectId:"p1",title:"Work"},{id:"b2",projectId:"p1",title:"Empty"}],placements:[p("b1",null,0),p("b2",null,1),p("t1","b1",0),p("t2","b1",1),p("t3",null,0)]});
const run=(s,q)=>mutate(s,{expectedRevision:s.revision,...q},legacy);
test("create nested and root buckets without adding tasks or changing progress",()=>{
 const s=base(),before=JSON.stringify(s);
 const a=run(s,{action:"createBucket",projectId:"p1",parentId:"b1",position:1,title:" New "});
 assert.equal(a.ok,true);assert.equal(a.writeReady,false);
 assert.equal(a.candidate.nextBucketId,4);
 assert.deepEqual(a.candidate.buckets.at(-1),{id:"b3",projectId:"p1",title:"New"});
 assert.deepEqual(a.projection.rows.filter(x=>x.parentId==="b1").map(x=>x.id),["t1","b3","t2"]);
 assert.deepEqual(a.projection.overall,project(s,legacy).overall);
 const b=run(a.candidate,{action:"createBucket",projectId:null,parentId:null,position:0,title:"Inbox"});
 assert.equal(b.ok,true);assert.equal(b.candidate.buckets.at(-1).id,"b4");
 assert.equal(JSON.stringify(s),before);
});
test("bucket rename retains identity, placement and records",()=>{
 const s=base(),r=run(s,{action:"renameBucket",id:"b1",title:"Research"});
 assert.equal(r.ok,true);assert.equal(r.candidate.buckets[0].title,"Research");
 assert.deepEqual(r.candidate.placements,s.placements);
 assert.deepEqual(r.candidate.document,s.document);
 assert.equal(run(s,{action:"renameBucket",id:"b1",title:"Work"}).reason,"NO_CHANGE");
 assert.equal(run(s,{action:"renameBucket",id:"b1",title:"\n"}).reason,"INVALID_TITLE");
});
test("only explicitly confirmed empty bucket deletion; counter never rewinds",()=>{
 const s=base(),del=(id,confirmed)=>run(s,{action:"deleteBucket",id,confirmed});
 assert.equal(del("b1",true).reason,"CHILDREN_PRESENT");
 assert.equal(del("b2",false).reason,"CONFIRM_REQUIRED");
 const r=del("b2",true);assert.equal(r.ok,true);
 assert.equal(r.candidate.nextBucketId,3);
 assert.deepEqual(r.candidate.document,s.document);
 const a=run(r.candidate,{action:"createBucket",projectId:"p1",parentId:null,position:1,title:"Replacement"});
 assert.equal(a.candidate.buckets.at(-1).id,"b3");
});
test("invalid bucket parent, title, position and stale revision refused",()=>{
 const s=base(),q={action:"createBucket",projectId:"p1",parentId:null,position:0,title:"New"};
 assert.equal(run(s,{...q,parentId:"t1"}).reason,"INVALID_BUCKET_PARENT");
 assert.equal(run(s,{...q,projectId:"p2",parentId:"b1"}).reason,"INVALID_BUCKET_PARENT");
 assert.equal(run(s,{...q,projectId:"p9"}).reason,"UNKNOWN_PROJECT");
 assert.equal(run(s,{...q,position:99}).reason,"INVALID_POSITION");
 assert.equal(run(s,{...q,title:""}).reason,"INVALID_TITLE");
 assert.equal(run(s,{...q,expectedRevision:0}).reason,"STALE_REVISION");
});
test("first subtask explicitly changes derived completion, not parent stored data",()=>{
 const s=base(),q={action:"addFirstSubtask",id:"t1",title:"Child",nowMs:now+1,confirmed:true};
 assert.equal(run(s,{...q,confirmed:false}).reason,"CONFIRM_REQUIRED");
 const r=run(s,q);assert.equal(r.ok,true);
 // Normalize the VM-created record into this realm; compare every field.
 assert.deepEqual(JSON.parse(JSON.stringify(r.candidate.document.tasks.find(t=>t.id==="t1"))),s.document.tasks[0]);
 assert.equal(r.candidate.document.tasks.at(-1).projectId,"p1");
 assert.equal(r.projection.rows.find(t=>t.id==="t1").progress.percent,0);
 assert.equal(r.projection.rows.find(t=>t.id==="t4").parentId,"t1");
 assert.equal(run(r.candidate,q).reason,"ALREADY_GROUP");
});
test("detach final child with explicit parent completion choice, preserve child",()=>{
 const s=base(),a=run(s,{action:"addFirstSubtask",id:"t1",title:"Child",nowMs:now+1,confirmed:true}).candidate;
 const q={action:"detachLastSubtask",id:"t4",nowMs:now+2,confirmed:true,parentDone:false};
 assert.equal(run(a,{...q,confirmed:false}).reason,"CONFIRM_REQUIRED");
 assert.equal(run(a,{...q,parentDone:null}).reason,"CONFIRM_REQUIRED");
 const b=run(a,q);assert.equal(b.ok,true);
 assert.equal(b.candidate.document.tasks.find(t=>t.id==="t1").done,false);
 assert.deepEqual(b.candidate.document.tasks.find(t=>t.id==="t4"),a.document.tasks.at(-1));
 assert.deepEqual(b.projection.rows.filter(x=>x.parentId==="b1").map(x=>x.id),["t1","t4","t2"]);
 assert.equal(b.projection.overall.total,4);
 assert.equal(run(a,{...q,parentDone:true}).candidate.document.tasks[0].done,true);
});
test("non-final detach and unknown targets refused",()=>{
 const s=base();
 assert.equal(run(s,{action:"detachLastSubtask",id:"t1",nowMs:now+1,confirmed:true,parentDone:true}).reason,"NOT_LAST_SUBTASK");
 assert.equal(run(s,{action:"renameBucket",id:"t1",title:"X"}).reason,"UNKNOWN_BUCKET");
 assert.equal(run(s,{action:"addFirstSubtask",id:"b1",title:"X",nowMs:now+1,confirmed:true}).reason,"UNKNOWN_TASK");
});
