const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict");
function load(name){const s=fs.readFileSync("widgets/"+name+".js","utf8").replace(/^\.pragma library\s*/,""),ctx=vm.createContext({});vm.runInContext(s,ctx);return ctx;}
const F=load("SoulFolderPolicy"),B=load("SoulBlendPolicy"),layer=(id,props={})=>Object.assign({id:"layer-"+id,visible:true,opacity:100,blendMode:"normal",content:[{}]},props),J=x=>JSON.parse(JSON.stringify(x));
let a=layer(1),b=layer(2,{opacity:50}),c=layer(3,{clipBaseId:b.id}),d=layer(4,{clipBaseId:b.id});let board={layers:[a,b,c,d]};
assert.equal(F.clipTarget(board,c),b.id);assert.equal(F.resolvedClip(board,d),b.id);
let ops=F.build(board,board.layers.map(l=>({layer:l,item:l.id})));
assert.deepEqual(J(ops.map(o=>[o.kind,o.item??o.id,o.clipped??false,o.opacity??null])),[["layer",a.id,false,1],["begin","clip:"+b.id,false,null],["layer",b.id,false,1],["layer",c.id,true,1],["layer",d.id,true,1],["end","clip:"+b.id,false,.5]]);
b.visible=false;assert.deepEqual(J(F.build(board,board.layers.map(l=>({layer:l,item:l.id}))).map(o=>o.item)),[a.id]);b.visible=true;
board.layers=[b,a,c,d];assert.equal(F.resolvedClip(board,c),null);assert.equal(F.resolvedClip(board,d),null);
board.layers=[a,b,c,d];c.folderId="folder-1";board.layerFolders=[{id:"folder-1",parentId:"",opacity:100,visible:true}];assert.equal(F.clipTarget(board,c),null);assert.equal(F.clipTarget(board,d),null);
const base=[255,0,0,128,0,0,0,0],src=[0,255,0,255,0,0,255,255];assert(B.clipCompose(base,src,"normal",1));assert.deepEqual(base,[0,255,0,128,0,0,0,0]);const dst=[0,0,0,0,0,0,0,0];assert(B.compose(dst,base,"normal",.5));assert.deepEqual(dst,[0,255,0,64,0,0,0,0]);assert(B.clipCompose(base,[255,0,0,128,0,0,255,255],"normal",.5));assert.equal(base[3],128);assert(base[0]>50&&base[0]<80);
console.log("SOUL_CLIP_POLICY_PASS");

// Correction joins its base's isolated accumulator, preserving all unrelated lower layers and alpha.
const fx=layer(5,{storageType:"adjustment",content:[],clipBaseId:b.id,adjustment:{version:1,brightness:20,contrast:0,hue:0,saturation:0}});
delete c.folderId;board={layers:[a,b,fx,c,d]};
assert.equal(F.resolvedClip(board,fx),b.id);assert.equal(F.resolvedClip(board,c),b.id);
ops=F.build(board,board.layers.map(l=>({layer:l,item:l.id})));
assert.deepEqual(J(ops.map(o=>[o.kind,o.item??o.id,o.clipped??false])),[["layer",a.id,false],["begin","clip:"+b.id,false],["layer",b.id,false],["adjustment",fx.id,false],["layer",c.id,true],["layer",d.id,true],["end","clip:"+b.id,false]]);
b.visible=false;assert.deepEqual(J(F.build(board,board.layers.map(l=>({layer:l,item:l.id}))).map(o=>o.item)),[a.id]);b.visible=true;
console.log("SOUL_CLIPPED_ADJUSTMENT_POLICY_PASS");
