"use strict";
const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const c=vm.createContext({});
vm.runInContext(fs.readFileSync("widgets/tasks/TaskHierarchyEditPolicyR3d3.js","utf8").replace(/^\.pragma library\s*$/m,""),c);
const rows=[{id:"b1",kind:"bucket",title:"Root",projectId:"p1",parentId:null,depth:0},{id:"t1",kind:"task",title:"Parent",projectId:"p1",parentId:"b1",depth:1},{id:"t2",kind:"task",title:"Child",projectId:"p1",parentId:"t1",depth:2},{id:"b2",kind:"bucket",title:"Empty",projectId:"p1",parentId:"b1",depth:1}];
const run=(id,a,t="",confirmed=false)=>c.build(rows,4,c.view(rows,4,id),a,t,confirmed);
const plain=x=>JSON.parse(JSON.stringify(x));
test("bucket and task creation carry exact parent, position and revision",()=>{
 assert.deepEqual(plain(run("b1","createBucket"," New ").request),{action:"createBucket",projectId:"p1",parentId:"b1",position:2,title:"New"});
 assert.equal(run("b1","create","Task").revision,4);
 assert.equal(run("b1","create","Task").writeReady,false);
});
test("first child and empty deletion require explicit confirmation",()=>{
 assert.equal(run("t2","create","New").reason,"CONFIRM_FIRST_CHILD");
 assert.equal(run("t2","create","New",true).request.confirmFirstChild,true);
 assert.equal(run("b2","delete").reason,"CONFIRM_DELETE");
 assert.equal(run("b2","delete","",true).request.action,"deleteBucket");
});
test("refuse group deletion, last child deletion and invalid rename",()=>{
 assert.equal(run("b1","delete","",true).reason,"ACTION_UNAVAILABLE");
 assert.equal(run("t2","delete","",true).reason,"ACTION_UNAVAILABLE");
 assert.equal(run("b2","renameBucket","Empty").reason,"NO_CHANGE");
 assert.equal(run("b2","renameBucket","").reason,"INVALID_TITLE");
});
test("stale revision and changed context refuse",()=>{
 const ctx=c.view(rows,4,"b1");
 assert.equal(c.build(rows,5,ctx,"create","X",true).reason,"STALE_CONTEXT");
 const changed=rows.map(r=>r.id==="b1"?{...r,title:"Changed"}:r);
 assert.equal(c.build(changed,4,ctx,"create","X",true).reason,"STALE_CONTEXT");
});

test("remaining controls shape narrow operations and refuse invalid targets",()=>{
 const ordered=rows.map((r,i)=>({...r,position:i===3?1:0,done:false}));
 const build=(id,action,title="",confirmed=false,destination=undefined,parentDone=null)=>
  c.build(ordered,4,c.view(ordered,4,id),action,title,confirmed,destination,parentDone);
 assert.equal(build("t1","renameTask","Renamed").request.title,"Renamed");
 assert.equal(build("t1","complete").reason,"ACTION_UNAVAILABLE");
 assert.equal(build("t2","complete").request.done,true);
 assert.equal(build("t2","detachLastSubtask","",true).reason,"CONFIRM_PARENT_STATE");
 assert.equal(build("t2","detachLastSubtask","",true,undefined,false).request.parentDone,false);
 assert.equal(build("t2","move","",false,"b2").reason,"INVALID_DESTINATION");
 assert.equal(build("t1","move","",false,"t2").reason,"INVALID_DESTINATION");
 assert.equal(build("t1","move","",false,"b2").request.parentId,"b2");
 assert.equal(build("t1","down").request.position,1);
 assert.equal(build("t1","up").reason,"INVALID_POSITION");
});
