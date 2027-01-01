const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=n=>fs.readFileSync(path.join(__dirname,"../../widgets",n),"utf8").replace(/^\.(pragma|import).*$/gm,"");
const Folders={};vm.createContext(Folders);vm.runInContext(read("SoulFolderPolicy.js"),Folders);const Style=require("../../widgets/SoulLayerStylePolicy.js");const Adjustment=require("../../widgets/SoulAdjustmentPolicy.js");const T={Folders,Style,Adjustment};vm.createContext(T);vm.runInContext(read("SoulTimelapsePolicy.js"),T);
const a={kind:"stroke",tool:"pen",color:"#ff0000",width:10,opacity:100,points:[[1,1]]},hidden={kind:"stroke",color:"#0000ff",width:10,opacity:100,points:[[2,2]]};
const board={size:120,layers:[{id:"layer-1",visible:true,opacity:100,content:[]},{id:"layer-2",visible:false,opacity:100,content:[hidden]}]};
let t=T.capture(board,T.start());assert.equal(t.frames.length,1);assert.equal(t.marks.length,0);board.layers[0].content=[a];t=T.capture(board,t);assert.equal(t.frames.length,2);assert.equal(t.marks.length,1);assert.equal(T.capture(board,t),t);board.layers[0].opacity=50;t=T.capture(board,t);assert.equal(t.frames.length,3);assert.equal(t.marks.length,1);assert.equal(T.materialize(t,2).layers[0].opacity,50);
assert.equal(T.state({...t,enabled:false}),"off");assert.equal(T.capture(board,{...t,enabled:false}).frames.length,3);const tooMany={...t,frames:Array(T.MAX_FRAMES).fill(t.frames[0])};const paused=T.capture(board,tooMany);assert(paused.paused);assert.equal(paused.frames.length,T.MAX_FRAMES);
assert.equal(T.utf8("aé😀"),7);console.log("SOUL_TIMELAPSE_POLICY_PASS visible only, immutable mark pool, exact replay, duplicate suppression, off/limit");

board.layers[0].layerStyle={version:1,colorOverlay:{enabled:true,color:"#00ff00",opacity:50}};t=T.capture(board,t);assert.deepEqual(JSON.parse(JSON.stringify(T.materialize(t,3).layers[0].layerStyle)),board.layers[0].layerStyle);assert.equal(t.frames.length,4);

board.layers[0].layerStyle={version:2,colorOverlay:{enabled:false,color:"#00ff00",opacity:50},outline:{enabled:true,color:"#ffffff",opacity:80,size:6}};t=T.capture(board,t);assert.deepEqual(JSON.parse(JSON.stringify(T.materialize(t,4).layers[0].layerStyle)),board.layers[0].layerStyle);assert.equal(t.frames.length,5);

board.layers[0].layerStyle={version:3,colorOverlay:Style.defaults().colorOverlay,outline:Style.outlineDefaults(),dropShadow:{enabled:true,color:"#0000ff",opacity:80,size:8,offsetX:12,offsetY:-4},outerGlow:{enabled:true,color:"#ff00ff",opacity:100,size:10}};t=T.capture(board,t);assert.deepEqual(JSON.parse(JSON.stringify(T.materialize(t,5).layers[0].layerStyle)),board.layers[0].layerStyle);assert.equal(t.frames.length,6);

board.layers.push({id:"layer-3",visible:true,opacity:65,storageType:"adjustment",adjustment:{...Adjustment.defaults(),hue:120},content:[]});t=T.capture(board,t);assert.deepEqual(JSON.parse(JSON.stringify(T.materialize(t,6).layers[1].adjustment)),board.layers[2].adjustment);assert.equal(t.marks.length,1);

const fx={version:4,colorOverlay:Style.defaults().colorOverlay,outline:{...Style.outlineDefaults(),antiAlias:false},dropShadow:Style.shadowDefaults(),outerGlow:Style.glowDefaults(),layerColor:{enabled:true,dark:"#102030",light:"#f0e0d0"},tone:{...Style.toneDefaults(),enabled:true},watercolorEdge:{enabled:true,size:5,strength:80}};
board.layers[0].layerStyle=fx;t=T.capture(board,t);assert.deepEqual(JSON.parse(JSON.stringify(T.materialize(t,t.frames.length-1).layers[0].layerStyle)),fx);
