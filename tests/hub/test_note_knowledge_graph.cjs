#!/usr/bin/env node
"use strict";
const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/hub/NoteKnowledgeGraphPolicy.js"),"utf8").replace(/^\.pragma library\s*/m,""),ctx);
const items=[{id:"n3",title:"Isolated",favorite:false,links:[],body:"PRIVATE"},
 {id:"n2",title:"Forest",favorite:true,links:["n1"]},
 {id:"n1",title:"Post Apollo",favorite:false,links:["n2"]}];
let g=ctx.project(items);
assert.equal(g.nodes.length,3);
assert.equal(g.edges.length,2);
assert.equal(g.nodes[0].id,"n1");
assert.equal(g.nodes[0].points,4);
assert.equal(g.nodes[1].points,5);
assert.equal(g.nodes[2].id,"n3");
assert.equal(JSON.stringify(g).includes("PRIVATE"),false);
assert.equal(JSON.stringify(g),JSON.stringify(ctx.project(items.slice().reverse())));
assert.equal(ctx.starVertices(4,12).length,8);
assert.equal(ctx.starVertices(5,15).length,10);
assert.equal(ctx.starVertices(6,15).length,0);
assert.equal(ctx.starVertices(4,-1).length,0);
assert.ok(Math.abs(ctx.starVertices(4,12)[0].y+12)<0.0001);
assert.equal(ctx.hit(g.nodes,g.nodes[1].x,g.nodes[1].y),"n2");
assert.equal(ctx.hit(g.nodes,-100,-100),"");
assert.equal(ctx.step(g.nodes,"n3",1),"n1");
assert.equal(ctx.step(g.nodes,"n1",-1),"n3");
assert.equal(ctx.step(g.nodes,"",1),"n1");
assert.equal(ctx.project([items[0],items[0]]).nodes.length,0);
assert.equal(ctx.project([{...items[0],links:["n99"]}]).nodes.length,0);
assert.equal(ctx.project([{...items[0],links:["n3"]}]).nodes.length,0);
assert.equal(ctx.project([{...items[0],links:["n2","n2"]},items[1],items[2]]).nodes.length,0);
const full=Array.from({length:100},(_,i)=>({id:"n"+(i+1),title:"Note "+i,favorite:i%2===0,links:[]}));
g=ctx.project(full);
assert.equal(g.nodes.length,100);
assert.ok(g.size<=1100);
for (const n of g.nodes) {
 assert.ok(n.x>=44-1e-8 && n.x<=g.size-44+1e-8);
 assert.ok(n.y>=44-1e-8 && n.y<=g.size-44+1e-8);
}
for(let i=0;i<g.nodes.length;i++)for(let j=i+1;j<g.nodes.length;j++){
 const a=g.nodes[i],b=g.nodes[j];
 assert.ok(Math.hypot(a.x-b.x,a.y-b.y)>44);
}
assert.equal(ctx.project(full.concat([{id:"n101",title:"Overflow",links:[]}])).nodes.length,0);
console.log("Notes graph: stable IDs, bounded layout, four/five-point geometry and read-only projection PASS");

const partial=ctx.project([{id:"n1",title:"One",links:["n99"],favorite:false}],true);
assert.equal(partial.nodes.length,1);
assert.equal(partial.edges.length,0);
assert.equal(partial.omitted,1);
