"use strict";
const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const {project,move}=require("./fixtures/TaskBucketsR3b2.cjs");
const legacy=vm.createContext({});
vm.runInContext(fs.readFileSync("services/hub/ApolloHubTodoPolicy.js","utf8").replace(/^\.pragma library\s*$/m,""),legacy);
const now=1800000000000;
const task=(i,done=false,projectId="p1")=>({id:"t"+i,title:"Task "+i,done,projectId,priority:"none",description:"",dueDate:null,createdAtMs:now,updatedAtMs:now});
const p=(id,parentId,position)=>({id,parentId,position});
const base=()=>({revision:4,nextBucketId:4,document:{version:3,nextId:8,nextProjectId:3,projects:[1,2].map(i=>({id:"p"+i,name:"Project "+i,createdAtMs:now,updatedAtMs:now})),tasks:[task(1,true),task(2),task(3,true),task(4,false,"p2")]},buckets:[{id:"b1",projectId:"p1",title:"Work"},{id:"b2",projectId:"p1",title:"Nested"},{id:"b3",projectId:"p1",title:"Empty"}],placements:[p("b1",null,0),p("b3",null,1),p("t1","b1",0),p("b2","b1",1),p("t2","b2",0),p("t3","b2",1),p("t4",null,0)]});
const run=s=>project(s,legacy);
const mv=(s,id,parentId,position)=>move(s,{expectedRevision:s.revision,id,parentId,position},legacy);
test("stable preorder and empty bucket excluded from completion",()=>{
    const s=base(),before=JSON.stringify(s),r=run(s);
    assert.equal(r.ok,true);
    assert.deepEqual(r.rows.map(x=>x.id),["b1","t1","b2","t2","t3","b3","t4"]);
    assert.deepEqual(r.overall,{done:2,total:4,percent:50,complete:false});
    assert.equal(r.rows.find(x=>x.id==="b3").progress.percent,null);
    assert.equal(JSON.stringify(s),before);
});
test("reorder siblings without changing task records or progress",()=>{
    const s=base(),r=mv(s,"t3","b2",0);
    assert.equal(r.ok,true);
    assert.deepEqual(r.projection.rows.filter(x=>x.parentId==="b2").map(x=>x.id),["t3","t2"]);
    assert.deepEqual(r.candidate.document,s.document);
    assert.deepEqual(r.projection.overall,run(s).overall);
});
test("move last task out of bucket leaves empty bucket intact",()=>{
    const s=base(),r=mv(s,"t1","b3",0);
    assert.equal(r.ok,true);
    assert.equal(r.projection.rows.find(x=>x.id==="b3").progress.percent,100);
    const r2=mv(r.candidate,"t1","b2",2);
    assert.equal(r2.ok,true);
    assert.equal(r2.projection.rows.find(x=>x.id==="b3").progress.percent,null);
});
test("move subtree retains all descendants and compacts old siblings",()=>{
    const s=base(),r=mv(s,"b2","b3",0);
    assert.equal(r.ok,true);
    assert.equal(r.projection.rows.find(x=>x.id==="t2").parentId,"b2");
    assert.deepEqual(r.projection.rows.filter(x=>x.parentId==="b1").map(x=>x.position),[0]);
    assert.deepEqual(r.candidate.buckets,s.buckets);
});
test("refuse invalid sibling order, missing placement, duplicate bucket",()=>{
    let s=base();s.placements[1].position=0;
    assert.equal(run(s).reason,"INVALID_ORDER");
    s=base();s.placements.pop();
    assert.equal(run(s).reason,"PLACEMENT_COUNT");
    s=base();s.buckets.push({...s.buckets[0]});
    assert.equal(run(s).reason,"INVALID_BUCKET");
});
test("refuse cycles, cross-project and accidental task-to-group conversion",()=>{
    const s=base();
    assert.equal(mv(s,"b1","b2",0).reason,"CYCLE");
    assert.equal(mv(s,"t1","t4",0).reason,"CROSS_PROJECT");
    assert.equal(mv(s,"b1","t2",0).reason,"BUCKET_UNDER_TASK");
    assert.equal(mv(s,"t1","t2",0).reason,"GROUP_CONVERSION_REVIEW");
    assert.equal(mv(s,"t1","b1",99).reason,"INVALID_POSITION");
    assert.equal(mv(s,"t1","b1",0).reason,"NO_CHANGE");
    assert.equal(move(s,{expectedRevision:3,id:"t1",parentId:null,position:0},legacy).reason,"STALE_OR_INVALID_REQUEST");
});
test("flat tasks preserve legacy progress and identity",()=>{
    const s=base();s.buckets=[];s.placements=[p("t1",null,0),p("t2",null,1),p("t3",null,2),p("t4",null,0)];
    const r=run(s),v=legacy.view("ready",s.document,"");
    assert.equal(r.ok,true);
    assert.equal(r.overall.total,v.total);
    assert.equal(r.overall.done,v.completed);
    assert.equal(r.writeReady,false);
});
