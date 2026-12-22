const assert=require("node:assert/strict");
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=f=>fs.readFileSync(path.resolve(__dirname,"../..",f),"utf8");
const scene=read("widgets/MediaDeckDesktopMediaScene.qml");
const geom=vm.runInNewContext(read("widgets/MediaDeckDesktopMediaGeometry.js").replace(/^\.pragma library/,"")+"\n({items,dragRect,parkedScale});");
const output={name:"DP-1",width:900,height:650};
const row=id=>({id,state:"ready",size:130,receipt:{kind:"take",identity:id,uri:"file:///"+id+".wav"},pose:{output:output.name,screenWidth:900,screenHeight:650,x:100,y:100}});
const items=geom.items([row("a"),row("b")],output.name,output.width,output.height);
const drops=[];
const c={output,readyItems:items,workingMode:false,raisedIds:[],capture:null,Geometry:geom,
 Qt:{point:(x,y)=>({x,y}),rect:(x,y,width,height)=>({x,y,width,height}),styleHints:{startDragDistance:8}},
 dropRequested:(...a)=>drops.push(a)};
vm.runInNewContext(scene.slice(scene.indexOf("    function raised("),scene.indexOf("    readonly property var readyItems"))+
 scene.slice(scene.indexOf("    function sameOutput("),scene.indexOf("    onOutputChanged:")),c);
const drag=item=>{c.begin(item,{x:110,y:110});c.move({x:200,y:200});c.finish({x:200,y:200},true)};
drag(items[0]);assert.equal(c.raised(items[0]),false);assert.equal(drops.length,1);
c.workingMode=true;assert.equal(c.raised(items[0]),false);
drag(items[0]);assert.equal(c.raised(items[0]),true);assert.equal(c.raised(items[1]),false);
drag(items[1]);assert.equal(c.raised(items[1]),true);
c.workingMode=false;assert.equal(c.raised(items[0]),false);
assert.match(scene,/onWorkingModeChanged: if \(!workingMode\) \{ capture=null; raisedIds=\[\]; \}/);
assert.match(scene,/model: Geometry.masks\(parked.items\)/);
assert.match(scene,/WlrLayershell.layer:upper \? WlrLayer.Overlay : WlrLayer.Bottom/);
for(const [file,item] of [["MediaDeckEjectedTakeDisc.qml","disc"],["MediaDeckLooseCassette.qml","token"]]){
 const source=read("widgets/"+file);
 const expr=source.match(/WlrLayershell.layer: ([\s\S]*?)\n    WlrLayershell.keyboardFocus/)[1];
 const state={workingMode:true,raisedForWork:true,portableGrabActive:false,portableOrderPulse:false,WlrLayer:{Overlay:"overlay",Top:"top",Bottom:"bottom"},[item]:{}};
 const layer=()=>vm.runInNewContext(expr,state);
 assert.equal(layer(),"overlay");
 state.workingMode=false;state.raisedForWork=false;assert.equal(layer(),"bottom");
 state.portableGrabActive=true;assert.equal(layer(),"overlay");
 state.portableGrabActive=false;assert.equal(layer(),"bottom");
 state.workingMode=true;assert.equal(layer(),"bottom");
 state.portableGrabActive=true;state.raisedForWork=true;assert.equal(layer(),"overlay");
 state.portableGrabActive=false;assert.equal(layer(),"overlay");
 state.workingMode=false;assert.equal(layer(),"bottom");
 assert.match(source,/onWorkingModeChanged: if \(!workingMode\) raisedForWork=false/);
}
assert.match(read("widgets/MediaDeckW.qml"),/mediaWorkingMode: menuOpen \|\| cordsVisible/);
console.log("Desktop-media layer policy: inactive drag settles, active pickup promotes exact item, closing lowers all");
