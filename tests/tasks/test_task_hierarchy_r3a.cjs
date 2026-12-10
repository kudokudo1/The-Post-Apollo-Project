"use strict";
const {test}=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const {project}=require("./fixtures/TaskHierarchyR3a.cjs");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync("services/hub/ApolloHubTodoPolicy.js","utf8").replace(/^\.pragma library\s*$/m,""),ctx);
const now=1800000000000;
const task=(id,done=false,projectId="p1")=>({id:"t"+id,title:"Task "+id,done,projectId,createdAtMs:now,updatedAtMs:now,priority:"none",description:"",dueDate:null});
const base=()=>({version:3,nextId:20,nextProjectId:4,projects:[1,2,3].map(i=>({id:"p"+i,name:"Project "+i,createdAtMs:now,updatedAtMs:now})),tasks:[task(1,true),task(2,true),task(3),task(4,true),task(5,false,"p2"),task(6,true,null)]});
const edge=(child,parent)=>({childId:"t"+child,parentId:"t"+parent});
const run=(d,e)=>project(d,e,ctx.validate);
test("flat records match existing completion counts and preserve source",()=>{
    const d=base(),before=JSON.stringify(d),r=run(d,[]);
    assert.equal(r.ok,true);
    assert.equal(r.writeReady,false);
    assert.equal(r.overall.total,ctx.view("ready",d,"").total);
    assert.equal(r.overall.done,ctx.view("ready",d,"").completed);
    assert.equal(JSON.stringify(d),before);
});
test("nested groups count each leaf once, not stored parent completion",()=>{
    const d=base(),e=[edge(2,1),edge(3,1),edge(4,3)],before=JSON.stringify([d,e]);
    const r=run(d,e);
    assert.equal(r.ok,true);
    assert.deepEqual(r.overall,{done:3,total:4,percent:75,complete:false});
    assert.deepEqual(r.rows.find(x=>x.id==="t1").progress,{done:2,total:2,percent:100,complete:true});
    assert.equal(r.rows.find(x=>x.id==="t3").storedDone,false);
    assert.equal(r.rows.find(x=>x.id==="t3").progress.complete,true);
    assert.equal(r.rows.find(x=>x.id==="t4").depth,2);
    assert.equal(r.projects.find(x=>x.id==="p3").percent,null);
    assert.equal(JSON.stringify([d,e]),before);
});
test("leaf completion recomputes ancestor without changing other branches",()=>{
    const d=base(),e=[edge(2,1),edge(3,1),edge(4,3)];
    const edited=ctx.update(d,"t4","done",false,now+1,false);
    assert.equal(edited.ok,true);
    const r=run(edited.document,e);
    assert.equal(r.rows.find(x=>x.id==="t1").progress.percent,50);
    assert.equal(r.projects.find(x=>x.id===null).percent,100);
    assert.equal(r.rows.find(x=>x.id==="t1").storedDone,true);
});
test("reject cycles, orphan edges, duplicate parents, cross-project and malformed relationships",()=>{
    const d=base();
    for(const [e,reason] of [
        [[edge(1,1)],"CYCLE"],[[edge(1,2),edge(2,1)],"CYCLE"],
        [[edge(1,2),edge(2,3),edge(3,1)],"CYCLE"],
        [[edge(9,1)],"UNKNOWN_OR_INVALID_EDGE"],[[edge(1,9)],"UNKNOWN_OR_INVALID_EDGE"],
        [[edge(2,1),edge(2,3)],"MULTIPLE_PARENTS"],[[edge(2,1),edge(2,1)],"MULTIPLE_PARENTS"],
        [[edge(5,1)],"CROSS_PROJECT"],[[edge(6,1)],"CROSS_PROJECT"],
        [[{...edge(2,1),extra:true}],"UNKNOWN_OR_INVALID_EDGE"]]){
        assert.deepEqual(run(d,e),{ok:false,reason,writeReady:false});
    }
});
test("bounded nesting and empty progress",()=>{
    const d=base();d.tasks=Array.from({length:10},(_,i)=>task(i+1));
    assert.equal(run(d,Array.from({length:8},(_,i)=>edge(i+2,i+1))).ok,true);
    assert.equal(run(d,Array.from({length:9},(_,i)=>edge(i+2,i+1))).reason,"DEPTH_LIMIT");
    d.tasks=[];
    assert.deepEqual(run(d,[]).overall,{done:0,total:0,percent:null,complete:false});
});
test("reject invalid existing records and unknown version without modifying them",()=>{
    const d=base();d.tasks.push(task(1));
    assert.equal(run(d,[]).reason,"INVALID_BASELINE");
    assert.equal(run({...base(),version:4},[]).reason,"INVALID_BASELINE");
});
test("existing source fields and import provenance survive projection untouched",()=>{
    const d=base();d.tasks[0].noteOrigin={noteId:"n1",title:"Task 1",occurrence:1};
    d.tasks[0].description="Existing notes";d.tasks[0].dueDate="2026-12-10";
    const before=JSON.stringify(d);
    assert.equal(run(d,[edge(2,1)]).ok,true);
    assert.equal(JSON.stringify(d),before);
});
