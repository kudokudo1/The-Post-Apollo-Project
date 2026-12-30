const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
const tone=vm.createContext({Float64Array});vm.runInContext(fs.readFileSync("widgets/SoulHalftonePolicy.js","utf8").replace(/^\.pragma.*$/m,""),tone);
const c=vm.createContext({Tone:tone});vm.runInContext(fs.readFileSync("widgets/SoulLayerLinkPolicy.js","utf8").replace(/^\.(pragma|import).*$/gm,""),c);
const plain=v=>JSON.parse(JSON.stringify(v));
const v={id:"layer-1",linkGroupId:"link-1",storageType:"vector",content:[{kind:"stroke",points:[[2,3],[4,5]],color:"#ffaa00"},{kind:"text",id:"text-1",x:10,y:10,width:24,height:24}]};
const r={id:"layer-2",linkGroupId:"link-1",storageType:"coverage8",coverageTint:"#ff0000",content:[{kind:"raster-patch",x:10,y:20,width:2,height:1,runs:[[0,0,2,0,0,0,127]]},{kind:"raster-cut",width:100,height:100,runs:[{x:11,y:20,w:1}]}],mask:{content:[{kind:"stroke",points:[[4,5],[5,5]]}]}};
assert(c.validBoard([v,r],2));assert(!c.validBoard([v,r],1));assert.equal(c.members([v,r],v).length,2);assert.equal(c.members([v],v).length,1);
const m=plain(c.move([v,r],15,20,100,100));assert(m.ok);assert.deepEqual(m.records[0].content[0].points,[[17,23],[19,25]]);assert.deepEqual(m.records[1].content[0].runs,r.content[0].runs);assert.equal(m.records[1].content[0].x,25);assert.deepEqual(m.records[1].mask.content[0].points,[[19,25],[20,25]]);assert(!c.move([v,r],-30,0,100,100).ok);assert(!c.move([v,{id:"img",content:[{kind:"image"}]}],1,1,100,100).ok);
assert.deepEqual(v.content[0].points,[[2,3],[4,5]]);console.log("SOUL_LINK_POLICY_PASS");

const h={id:"layer-3",linkGroupId:"link-1",storageType:"halftone",coverageTint:"#000000",halftoneRecipe:{version:1,spacing:8,size:100,angle:45,shape:"circle",originX:0,originY:0},content:[{kind:"raster-patch",x:20,y:20,width:2,height:1,runs:[[0,0,2,0,0,0,127]]}]};const hm=plain(c.move([r,h],7,9,100,100));assert(hm.ok);assert.equal(hm.records[1].halftoneRecipe.originX,7);assert.equal(hm.records[1].halftoneRecipe.originY,9);assert.deepEqual(hm.records[1].content[0].runs,h.content[0].runs);assert.equal(c.apply(h,hm.records[1]).halftoneRecipe.originX,7);console.log("HALFTONE_LINK_PHASE_PASS");
