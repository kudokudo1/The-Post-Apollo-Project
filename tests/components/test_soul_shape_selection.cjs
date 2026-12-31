const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const S={};vm.createContext(S);vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/SoulSparseRegionPolicy.js"),"utf8").replace(/^\.pragma library\n/,""),S);
const copy=v=>JSON.parse(JSON.stringify(v));
const shape=mode=>({mode,sides:6,starPoints:5,inner:45});
const rect=S.shapeSelection(100,100,shape("rectangle"),[30,20],[10,10]);assert(rect.ok);assert.equal(rect.pixels,200);assert.deepEqual(copy(rect.bounds),{x:10,y:10,w:20,h:10});
const ellipse=S.shapeSelection(100,100,shape("ellipse"),[40,40],[60,60]);assert.equal(ellipse.pixels,316);assert(S.contains(ellipse.runs,50,50));assert(!S.contains(ellipse.runs,40,40));
for(let y=40;y<60;y++)for(let x=40;x<60;x++)assert.equal(S.contains(ellipse.runs,x,y),((x+.5-50)**2+(y+.5-50)**2)<100);
for(const mode of ["triangle","polygon","star"]){
 const result=S.shapeSelection(100,100,shape(mode),[20,20],[80,80]);assert(result.ok);assert(S.contains(result.runs,50,50));assert(!S.contains(result.runs,20,20));
 const hull=S.selectionShapeOutline(shape(mode),[20,20],[80,80]);assert.equal(hull.length,mode==="triangle"?3:mode==="polygon"?6:10);assert.deepEqual(copy(result),copy(S.lasso(100,100,hull)));
}
const other=S.shapeSelection(100,100,shape("rectangle"),[40,10],[50,20]);
const add=S.combine(100,100,rect.runs,other.runs,"add");assert.equal(add.pixels,300);
const cut=S.shapeSelection(100,100,shape("rectangle"),[10,10],[15,15]);assert.equal(S.combine(100,100,add.runs,cut.runs,"subtract").pixels,275);
assert.equal(S.combine(100,100,add.runs,rect.runs,"intersect").pixels,200);
assert(!S.shapeSelection(100,100,shape("ellipse"),[0,0],[0,10]).ok);
assert(!S.shapeSelection(100,100,{...shape("star"),starPoints:33},[0,0],[10,10]).ok);
assert(!S.shapeSelection(100,100,shape("rectangle"),[-1,0],[20,20]).ok);
assert(!S.shapeSelection(1000000,1000000,shape("ellipse"),[0,0],[1000000,1000000]).ok);
const sparse=S.shapeSelection(1000000,1000000,shape("ellipse"),[999900,999900],[999920,999920]);assert.equal(sparse.pixels,316);
console.log("SOUL_SHAPE_SELECTION_POLICY_PASS exact filled rectangle/ellipse/triangle/polygon/star, reverse drag, sparse million coordinates, algebra and refusal");
