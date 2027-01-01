const assert=require("node:assert/strict");
const fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=f=>fs.readFileSync(path.resolve(__dirname,"../..",f),"utf8");
const scene=read("widgets/MediaDeckDesktopMediaScene.qml");
const saves=vm.runInNewContext(read("widgets/MediaDeckDesktopSavePolicy.js").replace(/^\.pragma library/,"")+"\n({equalSavedRecord});");
const policy=vm.runInNewContext(read("widgets/MediaDeckPortableMediaPolicy.js").replace(/^\.pragma library/,"")+"\n({sameOutput,workOn,layer,grabTier,looseLayer,sameMedia,closeCapture,shouldDemote});");
const Photo=vm.runInNewContext(read("components/PhysicalPhotoPrintPolicy.js")+"\n({valid,kind,geometry,rotatedBands,rotatedBounds});");
const geom=vm.runInNewContext(read("widgets/MediaDeckDesktopMediaGeometry.js").replace(/^\.pragma library/,"").replace(/^\.import .*$/m,"")+"\n({items,dragRect,parkedScale,bodyRects,contains,masks,clampPhoto});",{Photo});
const output={name:"DP-1",width:900,height:650}, other={name:"DP-2",width:900,height:650};
const mixer={screen:other,menuOpen:true,visible:true};
assert.equal(policy.workOn(output,true,mixer,false,output,[]),true);
assert.equal(policy.workOn(other,false,mixer,false,output,[]),true,"Mixer independently keeps its own output in work mode");
mixer.menuOpen=false;
assert.equal(policy.workOn(other,false,mixer,false,output,[]),false);
assert.equal(policy.workOn(output,true,mixer,false,output,[]),true,"closing one instrument does not close the other");
assert.equal(policy.workOn(output,false,mixer,true,output,[]),true,"visible factory cords");
assert.equal(policy.workOn(other,false,mixer,true,output,[]),false,"factory cords never grant unrelated outputs");
assert.equal(policy.workOn(other,false,mixer,true,output,[{screen:other,desktopRow:{id:"saved"}}]),false,"parked gear is not active cord work");
assert.equal(policy.workOn(other,false,mixer,true,output,[{screen:other,type:"usb-c"}]),true,"active gear's own output");
assert.equal(policy.workOn(other,false,mixer,false,output,[{screen:other,type:"usb-c"}]),false,"hidden cords do not grant work");
const shelf={screen:other,menuOpen:true,visible:true};
assert.equal(policy.workOn(other,false,mixer,false,output,[],shelf),true,"Shelf independently keeps its output active");
assert.equal(policy.workOn(output,false,mixer,false,output,[],shelf),false);
shelf.visible=false;
assert.equal(policy.workOn(other,false,mixer,false,output,[],shelf),false);
assert.equal(policy.looseLayer(true,true,false,false,false,"bottom","overlay"),"bottom");
assert.equal(policy.looseLayer(true,true,false,false,false,"overlay","overlay"),"overlay");
assert.equal(policy.looseLayer(true,true,true,false,false,"bottom","overlay"),"bottom");
assert.equal(policy.looseLayer(false,false,false,false,false,"","top"),"top");
const row=(id,tape=false)=>({id,state:"ready",size:tape?.6:130,
    receipt:tape?{kind:"cassette",identity:id,folder:"/fixture/"+id}:{kind:"take",identity:id,uri:"file:///"+id+".wav"},
    pose:{output:output.name,screenWidth:900,screenHeight:650,x:id==="a"?100:300,y:100}});
const items=geom.items([row("a"),row("b",true)],output.name,output.width,output.height);
const drops=[], cycles=[];
const c={output,readyItems:items,workingMode:false,ownerBusy:false,workPlacements:[],capture:null,PortableWork:policy,Geometry:geom,Saves:saves,
 Qt:{point:(x,y)=>({x,y}),rect:(x,y,width,height)=>({x,y,width,height}),styleHints:{startDragDistance:8}},
 orderReset:{restart(){cycles.push("order")}},upperOrderPulse:false,
 dropRequested:(...a)=>drops.push(a)};
vm.runInNewContext(scene.slice(scene.indexOf("    function closeWork("),scene.indexOf("    property bool upperOrderPulse"))+
 scene.slice(scene.indexOf("    function requestUpperOrder("),scene.indexOf("    Timer {\n        id:orderReset"))+
 scene.slice(scene.indexOf("    function sameOutput("),scene.indexOf("    onOutputChanged:")),c);
function pickup(item,x,y) {
    const shown=c.present(item);
    c.begin(shown,{x:shown.x+shown.w*shown.viewScale*.3,y:shown.y+shown.h*shown.viewScale*.3});
    c.move({x,y});
}
function release(x,y){c.finish({x,y},true);}
function drag(item,x,y){pickup(item,x,y);release(x,y);}
drag(items[0],200,200);
assert.equal(c.raised(items[0]),false);
assert.equal(drops.at(-1)[4],false,"inactive desktop move never asks for work resume");
assert.equal(c.present(items[0]).viewScale,geom.parkedScale);
c.workingMode=true;
assert.equal(c.raised(items[0]),false,"opening alone doesn't raise saved media");
pickup(items[0],220,210);
assert.equal(c.capture.dragScale,1);
release(220,210);
assert.equal(c.raised(items[0]),true);
assert.equal(c.present(items[0]).viewScale,1);
assert.equal(c.present(items[0]).x,drops.at(-1)[2].x,"full pose follows exact release");
assert.equal(c.raised(items[1]),false,"other saved media stays parked");
assert.equal(drops.at(-1)[4],true);
const full=c.present(items[0]), parked=items[0];
assert.ok(geom.contains(geom.bodyRects(full),full.w*.65,full.h*.5));
assert.equal(geom.contains(geom.bodyRects(parked),full.w*.65,full.h*.5),false,"upper hit geometry uses full size");
drag(items[1],390,240);
assert.equal(c.present(items[1]).viewScale,1);
assert.equal(c.raised(items[1]),true,"cassette shares exact upper lifecycle");
assert.ok(cycles.length>=2);
pickup(items[1],430,270);
const captured=c.capture, before=c.workPlacements;
c.workingMode=false;c.closeWork();
assert.equal(c.capture.item.row,captured.item.row,"closing cannot discard an implicit grab");
assert.equal(c.capture.workAllowed,false);
assert.equal(c.workPlacements,before,"no delegate/model mutation during held drag");
c.workingMode=true;
release(440,280);
assert.equal(drops.at(-1)[4],false,"reopen during old grab cannot grant new work drop");
assert.equal(c.raised(items[0]),false);assert.equal(c.raised(items[1]),false);
drag(items[1],400,200);
assert.equal(c.raised(items[1]),true);
const replacement={...items[1],row:{...items[1].row,receipt:{...items[1].row.receipt,identity:"changed"}}};
assert.equal(c.raised(replacement),false,"same ID is not same receipt");
c.workingMode=false;c.closeWork();
assert.equal(c.capture,null);assert.equal(c.present(items[1]).viewScale,geom.parkedScale);
c.workingMode=true;
assert.equal(c.raised(items[1]),false);
c.ownerBusy=true;pickup(items[1],400,200);assert.equal(c.capture,null,"pending exact owner transaction blocks new pickup");
c.ownerBusy=false;
const realDrop=c.dropRequested;
c.dropRequested=()=>false;drag(items[1],400,200);
assert.equal(c.raised(items[1]),false,"owner refusal cannot masquerade as promoted work");
c.dropRequested=realDrop;drag(items[1],400,200);
assert.equal(c.raised(items[1]),true);
c.rejectWork(items[1].row);assert.equal(c.raised(items[1]),false,"failed exact resume restores the saved projection");
assert.match(scene,/model: Geometry.masks\(parked.items\)/);
assert.match(scene,/width:modelData.w\*modelData.viewScale/);
assert.match(scene,/WlrLayershell.layer:upper \? \(scene.upperOrderPulse \? WlrLayer.Top : WlrLayer.Overlay\) : WlrLayer.Bottom/);
for(const [file,item] of [["MediaDeckEjectedTakeDisc.qml","disc"],["MediaDeckLooseCassette.qml","token"]]){
 const source=read("widgets/"+file);
 assert.match(source,/MediaDeckPortableLayerState/);
 assert.match(source,/portableLayer: looseLayerState.layer/);
 assert.match(source,new RegExp("eligible: !!(?:layer|window)\\."+item));

}
const deck=read("widgets/MediaDeckW.qml"), shell=read("shell.qml"), owner=read("widgets/MediaDeckDesktopMediaOwner.qml");
assert.match(deck,/PortableWork.workOn\(output,desktopGearWorkOn\(output\),desktopMixerOwner/);
assert.match(shell,/property: "desktopMixerOwner"\s*when: !!target\s*value: sharedVolumeDock.mixerWindow/);
assert.equal((deck.match(/workingMode:deck.mediaWorkOn\(disc \? parkedOutput : output\)/g)||[]).length,2);
assert.match(deck,/workingMode:deck.mediaWorkOn\(token \? parkedOutput : output\)/);
assert.match(deck,/workOnOutput: output=>deck.mediaWorkOn\(output\)/);
assert.match(owner,/const plan=workDrop && prepareResume/);
assert.match(owner,/workingMode:typeof owner.workOnOutput==="function" && owner.workOnOutput\(output\)===true/);
console.log("DESKTOP_MEDIA_LAYER_POLICY_PASS // exact work scale, output, close during grab, no auto-promotion");
