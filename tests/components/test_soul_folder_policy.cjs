const vm=require("node:vm"),fs=require("node:fs"),assert=require("node:assert/strict");
const c=vm.createContext({});vm.runInContext(fs.readFileSync("widgets/SoulFolderPolicy.js","utf8").replace(".pragma library",""),c);
const board={layerFolders:[{id:"folder-1",parentId:"",opacity:50,visible:true,blendMode:"multiply"},{id:"folder-2",parentId:"folder-1",locked:true,collapsed:true}]};
const layers=[{id:"a",visible:true,opacity:100,folderId:"folder-1"},{id:"b",visible:true,opacity:100},{id:"c",visible:true,opacity:100,folderId:"folder-2"}];
const src=layers.map(l=>({layer:l,item:l.id})),ops=c.build(board,src);
assert.equal(JSON.stringify(ops.map(x=>x.kind+":"+(x.item??x.id))),JSON.stringify(["begin:folder-1","layer:a","begin:folder-2","layer:c","end:folder-2","end:folder-1","layer:b"]));
assert.equal(c.maxDepth(ops),2);assert.equal(c.locked(board,layers[0]),false);assert.equal(c.locked(board,layers[2]),true);assert.equal(c.visible(board,layers[2]),true);
board.layerFolders[0].visible=false;assert.equal(c.visible(board,layers[2]),false);assert.equal(c.build(board,src).length,1);
console.log("GROUP POLICY PASS");

// Exact hierarchy roots, stable selected order, and structural replay without
// replacing any pigment records. A selected ancestor and descendant move once.
const model={layers:[{id:"layer-1",content:[{x:1}],visible:true},{id:"layer-2",folderId:"folder-1",content:[{x:2}],visible:true},{id:"layer-3",content:[{x:3}],visible:true}],layerFolders:[{id:"folder-1",parentId:"",name:"F",visible:true,locked:false}],selectedLayerId:"layer-1",selectedFolderId:"folder-1",nextLayerFolderId:2};
const p=c.groupPlan(model,["folder-1","layer-2","layer-1"],2);
assert.equal(p.ok,true);assert.equal(p.folder.parentId,"");
const prior=JSON.stringify(c.groupState(model)),marks=model.layers.map(l=>l.content),entry=Object.assign({},p,{selectedBefore:"layer-1",folderBefore:"folder-1",selectedAfter:"layer-1",folderAfter:"folder-2"});
assert.equal(c.replayGroup(model,entry,false),true);assert.equal(model.layerFolders.find(f=>f.id==="folder-1").parentId,"folder-2");assert.equal(model.layers[1].folderId,"folder-1");assert.equal(model.layers[0].folderId,"folder-2");
assert.ok(model.layers.every((l,i)=>l.content===marks[i]));assert.equal(c.replayGroup(model,entry,true),true);assert.equal(JSON.stringify(c.groupState(model)),prior);assert.equal(model.nextLayerFolderId,3);assert.equal(c.replayGroup(model,entry,false),true);
assert.equal(c.groupPlan(model,[],3).ok,true);model.layers[1].locked=true;assert.equal(c.groupPlan(model,["folder-1"],3).ok,false);model.layers[1].locked=false;
const clip={layers:[{id:"layer-1",visible:true},{id:"layer-2",visible:true,clipBaseId:"layer-1"}],layerFolders:[]};assert.equal(c.groupPlan(clip,["layer-1"],1).ok,false);assert.equal(c.groupPlan(clip,["layer-1","layer-2"],1).ok,true);
console.log("GROUP SELECTED POLICY PASS");
const nested={layers:[{id:"a",folderId:"f",content:[{x:1}],visible:true},{id:"b",content:[{x:2}],visible:true},{id:"c",folderId:"g",content:[{x:3}],visible:true}],layerFolders:[{id:"f",parentId:"",visible:true,opacity:100,blendMode:"normal"},{id:"g",parentId:"f",visible:true,opacity:100,blendMode:"normal"}],selectedLayerId:"a",selectedFolderId:"f"};
const u0=JSON.stringify(c.groupState(nested)),originalMarks=new Map(nested.layers.map(l=>[l.id,l.content]));
let u=c.ungroupPlan(nested,["f"]);
assert.equal(u.ok,true);
u=Object.assign(u,{selectedBefore:"a",folderBefore:"f",selectedAfter:"a",folderAfter:""});
assert.equal(c.replayUngroup(nested,u,false),true);
assert.equal(JSON.stringify(nested.layers.map(l=>l.id)),JSON.stringify(["a","c","b"]));
assert.equal(nested.layerFolders.length,1);assert.equal(nested.layerFolders[0].parentId,"");assert.equal(nested.layers.find(l=>l.id==="c").folderId,"g");
assert.ok(nested.layers.every(l=>l.content===originalMarks.get(l.id)));
assert.equal(c.replayUngroup(nested,u,true),true);assert.equal(JSON.stringify(c.groupState(nested)),u0);
const both=c.ungroupPlan(nested,["f","g"]);assert.equal(both.ok,true);assert.equal(both.after.folders.length,0);
nested.layerFolders[0].opacity=50;assert.equal(c.ungroupPlan(nested,["f"]).ok,false);nested.layerFolders[0].opacity=100;
nested.layers[2].locked=true;assert.equal(c.ungroupPlan(nested,["f"]).ok,false);nested.layers[2].locked=false;
assert.equal(c.ungroupPlan(nested,[]).ok,false);
console.log("UNGROUP SELECTED POLICY PASS");

// Visual hierarchy is top-first, sibling storage stays bottom-first. A group
// occupies its first member's position even when that member has no source.
const a={id:"a",folderId:"f",visible:false,opacity:100}, b={id:"b",visible:true,opacity:100},d={id:"c",folderId:"f",visible:true,opacity:100};
const stable={layers:[a,b,d],layerFolders:[{id:"f",parentId:"",visible:true,opacity:100}]};
const ids=ops=>Array.from(ops,x=>x.kind+":"+(x.item??x.id));
assert.deepEqual(ids(c.build(stable,[{layer:b,item:"b"},{layer:d,item:"c"}])),["begin:f","layer:c","end:f","layer:b"]);
assert.deepEqual(Array.from(c.rows(stable,stable.layers,true),r=>r.id),["b","f","c","a"]);
assert.deepEqual(Array.from(c.rows(stable,stable.layers),r=>r.id),["f","a","c","b"]);
stable.layerFolders[0].collapsed=true;assert.deepEqual(Array.from(c.rows(stable,stable.layers,true),r=>r.id),["b","f"]);
assert.deepEqual(ids(c.build(stable,[{layer:b,item:"b"},{layer:d,item:"c"}])),["begin:f","layer:c","end:f","layer:b"]);
console.log("TOP FIRST FOLDER STACK POLICY PASS");
const throughBoard={layers:[{id:"a",visible:true,opacity:100},{id:"adjust",visible:true,opacity:100,folderId:"f",storageType:"adjustment",adjustment:{brightness:15}}],layerFolders:[{id:"f",parentId:"",blendMode:"pass-through",opacity:50}]};
const throughOps=c.build(throughBoard,throughBoard.layers.map(l=>({layer:l,item:l.id})));assert.equal(throughOps[1].passThrough,true);assert.equal(throughOps[2].kind,"adjustment");assert.equal(throughOps[3].mode,"pass-through");assert.equal(throughOps[3].opacity,.5);assert.equal(c.maxDepth(throughOps),1);
console.log('GROUP PASS THROUGH GRAPH PASS');
const groupClip={layers:[{id:"outside",visible:true,opacity:100},{id:"base",folderId:"folder-1",visible:true,opacity:50},{id:"top",visible:true,opacity:100,clipBaseId:"folder-1"},{id:"adjust",storageType:"adjustment",visible:true,opacity:100,clipBaseId:"folder-1"}],layerFolders:[{id:"folder-1",parentId:"",visible:true,opacity:60,blendMode:"normal"}]};
assert.equal(c.clipTarget(groupClip,groupClip.layers[2]),"folder-1");assert.equal(c.resolvedClip(groupClip,groupClip.layers[3]),"folder-1");
let groupOps=c.build(groupClip,groupClip.layers.map(l=>({layer:l,item:l.id})));assert.deepEqual(Array.from(groupOps,q=>q.kind+":"+(q.item??q.id)),["layer:outside","begin:clip:folder-1","layer:base","layer:top","adjustment:adjust","end:clip:folder-1"]);assert.equal(groupOps[3].clipped,true);assert.equal(groupOps[5].opacity,.6);
assert.equal(c.folderScope(groupClip,"folder-1").layers[0].id,"base");assert.equal(c.folderScope(groupClip,"folder-1").board.layerFolders[0].parentId,"");
groupClip.layerFolders[0].visible=false;assert.deepEqual(Array.from(c.build(groupClip,groupClip.layers.map(l=>({layer:l,item:l.id}))),q=>q.item),["outside"]);
groupClip.layerFolders[0].visible=true;groupClip.layerFolders[0].blendMode="pass-through";assert.equal(c.clipTarget(groupClip,groupClip.layers[2]),null);assert.equal(c.clipUnavailableReason(groupClip,groupClip.layers[2]),"NORMAL FOLDER REQUIRED FOR CLIPPING");assert.equal(c.folderScope(groupClip,"folder-1"),null);
console.log("NORMAL FOLDER CLIP GRAPH PASS");
