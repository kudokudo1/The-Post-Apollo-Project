const vm=require("node:vm"),fs=require("node:fs"),assert=require("node:assert/strict");
const c=vm.createContext({});vm.runInContext(fs.readFileSync("widgets/SoulFolderPolicy.js","utf8").replace(".pragma library",""),c);
const board={layerFolders:[{id:"folder-1",parentId:"",opacity:50,visible:true,blendMode:"multiply"},{id:"folder-2",parentId:"folder-1",locked:true,collapsed:true}]};
const layers=[{id:"a",visible:true,opacity:100,folderId:"folder-1"},{id:"b",visible:true,opacity:100},{id:"c",visible:true,opacity:100,folderId:"folder-2"}];
const src=layers.map(l=>({layer:l,item:l.id})),ops=c.build(board,src);
assert.equal(JSON.stringify(ops.map(x=>x.kind+":"+(x.item??x.id))),JSON.stringify(["begin:folder-1","layer:a","begin:folder-2","layer:c","end:folder-2","end:folder-1","layer:b"]));
assert.equal(c.maxDepth(ops),2);assert.equal(c.locked(board,layers[0]),false);assert.equal(c.locked(board,layers[2]),true);assert.equal(c.visible(board,layers[2]),true);
board.layerFolders[0].visible=false;assert.equal(c.visible(board,layers[2]),false);assert.equal(c.build(board,src).length,1);
console.log("GROUP POLICY PASS");
