"use strict";
const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const c=vm.createContext({});
vm.runInContext(fs.readFileSync("widgets/tasks/TaskHierarchyPreviewPolicyR3d1.js","utf8").replace(/^\.pragma library\s*$/m,""),c);
const rows=[
 {id:"b1",parentId:null,depth:0,projectId:"p1"},
 {id:"t1",parentId:"b1",depth:1,projectId:"p1"},
 {id:"t2",parentId:"t1",depth:2,projectId:"p1"},
 {id:"b2",parentId:"b1",depth:1,projectId:"p1"},
 {id:"t3",parentId:null,depth:0,projectId:"p2"}];
const ids=(closed)=>Array.from(c.visibleRows(rows,closed),r=>r.id);
test("nested visibility preserves order and source",()=>{
 const before=JSON.stringify(rows);
 assert.deepEqual(ids([]),["b1","t1","t2","b2","t3"]);
 assert.deepEqual(ids(["b1"]),["b1","t3"]);
 assert.deepEqual(ids(["t1"]),["b1","t1","b2","t3"]);
 assert.equal(JSON.stringify(rows),before);
});
test("selection follows nearest visible ancestor",()=>{
 assert.equal(c.selection(rows,["b1"],"t2"),"b1");
 assert.equal(c.selection(rows,["t1"],"t2"),"t1");
 assert.equal(c.selection(rows,[],"missing"),"");
});
test("collapse toggle preserves nested state and refuses leaves",()=>{
 assert.deepEqual(Array.from(c.toggle(rows,["t1"],"b1")),["t1","b1"]);
 assert.deepEqual(Array.from(c.toggle(rows,["t1","b1"],"b1")),["t1"]);
 assert.deepEqual(Array.from(c.toggle(rows,[],"b2")),[]);
});
test("invalid preorder, duplicate ID and cross-project child refused",()=>{
 for(const invalid of [[rows[1]], [rows[0],rows[0]], [rows[0],{...rows[1],projectId:"p2"}],
 [rows[0],{...rows[2],depth:2}]])
 assert.equal(c.visibleRows(invalid,[]).length,0);
});
