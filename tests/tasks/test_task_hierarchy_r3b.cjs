"use strict";
const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),vm=require("node:vm");
const {mutate,validate}=require("./fixtures/TaskHierarchyR3b.cjs");
const legacy=vm.createContext({});
vm.runInContext(fs.readFileSync("services/hub/ApolloHubTodoPolicy.js","utf8").replace(/^\.pragma library\s*$/m,""),legacy);
const now=1800000000000;
const task=(id,projectId="p1")=>({id:"t"+id,title:"Task "+id,done:false,projectId,createdAtMs:now,updatedAtMs:now,priority:"none",description:"",dueDate:null});
const e=(child,parent)=>({childId:"t"+child,parentId:"t"+parent});
const state=()=>({revision:2,document:{version:3,nextId:10,nextProjectId:3,projects:[1,2].map(i=>({id:"p"+i,name:"Project "+i,createdAtMs:now,updatedAtMs:now})),tasks:[task(1),task(2),task(3),task(4),task(5),task(6),task(7,"p2")]},edges:[e(2,1),e(3,1),e(5,4),e(6,4)]});
const run=(s,r)=>mutate(s,{expectedRevision:s.revision,...r},legacy);
const move=(s,id,parent)=>run(s,{action:"move",taskId:"t"+id,parentId:parent===null?null:"t"+parent});
test("move between existing groups preserves task identity and unrelated records",()=>{
    const s=state(),before=JSON.stringify(s),r=move(s,2,4);
    assert.equal(r.ok,true);
    assert.equal(r.writeReady,false);
    assert.equal(r.candidate.revision,3);
    assert.deepEqual(r.candidate.document,s.document);
    assert.equal(r.projection.rows.find(x=>x.id==="t2").parentId,"t4");
    assert.equal(r.projection.overall.total,validate(s,legacy).overall.total);
    assert.equal(JSON.stringify(s),before);
});
test("detach a child without changing record identity",()=>{
    const s=state(),r=move(s,2,null);
    assert.equal(r.ok,true);
    assert.equal(r.projection.rows.find(x=>x.id==="t2").parentId,null);
    assert.deepEqual(r.candidate.document,s.document);
});
test("move an entire group preserves descendants and rolls up progress",()=>{
    const s=state(),r=move(s,1,4);
    assert.equal(r.ok,true);
    assert.equal(r.projection.rows.find(x=>x.id==="t2").depth,2);
    assert.equal(r.projection.rows.find(x=>x.id==="t4").progress.total,4);
});
test("reject self, cycles, implicit conversion and last-child removal",()=>{
    const s=state();
    assert.equal(move(s,1,1).reason,"CYCLE");
    assert.equal(move(s,2,3).reason,"GROUP_CONVERSION_REVIEW");
    const nested=move(s,1,4).candidate;
    assert.equal(move(nested,4,1).reason,"CYCLE");
    const one=move(s,2,null).candidate;
    assert.equal(move(one,3,null).reason,"LAST_CHILD_REVIEW");
});
test("cross-project moves, stale requests and no-ops are refused",()=>{
    const s=state();s.document.tasks.push(task(8,"p2"));s.edges.push(e(8,7));
    assert.equal(move(s,2,7).reason,"CROSS_PROJECT");
    assert.equal(move(s,2,1).reason,"NO_CHANGE");
    assert.equal(move(s,2,9).reason,"UNKNOWN_PARENT");
    assert.equal(mutate(s,{action:"move",taskId:"t2",parentId:null,expectedRevision:1},legacy).reason,"STALE_REVISION");
});
test("delete confirmed leaf only, no cascade or implicit conversion",()=>{
    const s=state(),del=(s,id,confirmed)=>run(s,{action:"delete",taskId:"t"+id,confirmed});
    assert.equal(del(s,1,true).reason,"CHILDREN_PRESENT");
    assert.equal(del(s,2,false).reason,"CONFIRM_REQUIRED");
    const r=del(s,2,true);
    assert.equal(r.ok,true);
    assert.equal(r.candidate.document.tasks.length,s.document.tasks.length-1);
    assert.equal(r.candidate.document.nextId,s.document.nextId);
    assert.equal(del(r.candidate,3,true).reason,"LAST_CHILD_REVIEW");
});
test("leaf completion derives parent progress and preserves original stored group flag",()=>{
    const s=state(),done=(id)=>run(s,{action:"complete",taskId:"t"+id,done:true,nowMs:now+1});
    assert.equal(done(1).reason,"DERIVED_GROUP_COMPLETION");
    const r=done(2);
    assert.equal(r.ok,true);
    assert.equal(r.projection.rows.find(x=>x.id==="t1").progress.percent,50);
    assert.equal(r.candidate.document.tasks.find(t=>t.id==="t1").done,false);
    assert.equal(s.document.tasks.find(t=>t.id==="t2").done,false);
});
