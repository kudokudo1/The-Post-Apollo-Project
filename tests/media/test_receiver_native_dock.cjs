const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const q=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const part=(a,b)=>q.slice(q.indexOf(a),q.indexOf(b,q.indexOf(a)));
const c={menuOpen:true,receiverBayOpen:true,receiverDetached:false,receiverPreferredHeight:70,
    pxNativeDetachAvailable:true,plugDragLayer:{},pendingNativeDockMap:"",
    receiverMotion:{ready:true}, receiverSection:{width:412,height:73},
    receiverNativeHost:{status:1},Loader:{Error:3},sharedJackScale:.78,
    begun:null, screen:{width:1500,height:900}};
const geometry = fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckCordGeometry.js"),"utf8").replace(/^\.pragma library/m,"");
c.CordGeometry = vm.runInNewContext(geometry + "\n({mountedPoint})");
c.beginNativeDetach=id=>{c.begun=id;};
vm.runInNewContext(part("    function receiverOutputPoint(","    readonly property int receiverBaseOpenHeight"),c);
assert.equal(c.toggleNativeReceiver(),true);
assert.equal(c.begun,"receiver");
assert.equal(c.receiverNativeWidth,412);
assert.equal(c.receiverNativeHeight,73);
assert.equal(c.receiverNativeSocketScale,.78);
c.receiverDetached=true;
assert.equal(c.toggleReceiverBay(),true);
assert.equal(c.receiverBayOpen,false);
assert.equal(c.receiverDetached,true,"collapse doesn't transfer ownership");
c.receiverMotion.ready=false;
assert.equal(c.toggleNativeReceiver(),false,"can't return to an absent rail");
c.toggleReceiverBay();
c.receiverMotion.ready=true;
assert.equal(c.toggleNativeReceiver(),true);
assert.equal(c.receiverDetached,false);
c.receiverDetached=true;
const accessoryHost={};
const item={parent:accessoryHost,x:0,y:0,width:10,height:10,rotation:0,scale:1,transformOrigin:0,mapToItem:(host,x,y)=>({x:x+3,y:y+4})};
c.receiverNativeOwner={accessoryHost,hasExactOriginOn:()=>true,pointOnOutput:(at)=>({x:at.x+200,y:at.y+300})};
const real=c.receiverOutputPoint(item,15,20);
assert.equal(real.x,218); assert.equal(real.y,324);
c.receiverNativeOwner.hasExactOriginOn=()=>false;
assert.equal(c.receiverOutputPoint(item,15,20),null,"does not fabricate unverified native coordinates");
const mouse=part("        id: receiverBayKey","        id: sideMixerKey");
assert.match(mouse,/acceptedButtons: Qt.LeftButton \| Qt.MiddleButton/);
assert.match(mouse,/event.button===Qt.RightButton\) deck.toggleNativeReceiver\(\);\s+else deck.toggleReceiverBay\(\)/);
assert.match(q,/px2NativeHost.item, receiverNativeHost.item\]/);
assert.doesNotMatch(q,/text: "RECEIVER DOCK"/);
assert.match(q,/objectName: "mediaDeckReceiverOpenRailJoint"[\s\S]*?inset: 18[\s\S]*?model: 2[\s\S]*?MediaDeckDockArm \{/);
assert.match(q,/xScale: guide\.index \? -1 : 1/);
assert.match(q,/height: housing\.apertureDepth\s*intersection: Intersection\.Subtract/);
assert.match(q,/Math\.min\(deck\.sectionSpacing, deck\.receiverBayHeight\)/);
assert.match(q,/id: receiverDeviceFace[\s\S]*?parent: deck.receiverNativeOwner\?\.faceHost/);
assert.match(q,/const p=CordGeometry\.mountedPoint\(item,deck\.contentItem,x,y\);/);
const aperture = {};
for (const key of ["receiverSectionTop","receiverSeamDepth","apertureTop","apertureBottom","apertureDepth"]) {
    const expression=q.match(new RegExp("readonly property real "+key+": ([\\s\\S]*?)(?=\\n\\s*(?:readonly property|//|\\n))"))[1].trim();
    aperture[key]=expression;
}
function apertureAt(receiverDetached, receiverBayHeight, receiverBayGap, menuOpen=true) {
    const fixture={deck:{receiverDetached,receiverBayHeight,receiverBayGap,menuOpen,sectionSpacing:10},
        deckSections:{y:82},receiverSection:{y:48,height:receiverBayHeight}};
    for (const [key,expr] of Object.entries(aperture))
        fixture[key]=vm.runInNewContext(expr,fixture);
    return [fixture.apertureTop,fixture.apertureBottom,fixture.apertureDepth];
}
assert.deepEqual(apertureAt(false,70,10),[120,130,10],"docked: only the upper seam is open");
assert.deepEqual(apertureAt(true,70,10),[120,210,90],"detached: whole bay and both seams are open");
assert.deepEqual(apertureAt(true,30,4),[120,164,44],"detached tuck follows actual bay height");
assert.deepEqual(apertureAt(true,0,0),[130,130,0],"tucked: continuous closed shell");
assert.deepEqual(apertureAt(true,70,10,false),[130,130,0],"no opening with deck closed");
console.log("PASS independent receiver/bay ownership, native socket verification, forward and reverse gestures");

const closeCtx={deckFrame:{managedChrome:{item:{closeContextMenus(){}}}}};
vm.runInNewContext(part("    function closeDetachedModule(","    function toggleNativeReceiver("),closeCtx);
for(const [which,detached,open] of [
    ["receiver","receiverDetached","receiverBayOpen"],["tray","contextTrayDetached","contextTrayManualOpen"],
    ["px6","px6Detached","sideMixerOpen"],["px7","px7Detached","rightSidePanelOpen"],
    ["optical","opticalDetached","opticalOpen"],["px1","px1Detached","keyboardPreviewOpen"],["px2","px2Detached","px2Open"]
]){
    closeCtx[detached]=closeCtx[open]=true;
    assert.equal(closeCtx.closeDetachedModule(which),true);
    assert.equal(closeCtx[detached],false);
    assert.equal(closeCtx[open],false);
}
const shell=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckPxNativeDetachWindow.qml"),"utf8");
assert.match(shell,/target: nativeHostSurface.nativeWindow[\s\S]*?function onClosing\(event\)[\s\S]*?event.accepted = false;\s+detached.tuckRequested\(\);/);
console.log("PASS close ⇒ return/tuck for all modules; main close and drag-dock remain independent");

const grip=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckNameplateGrip.qml"),"utf8");
assert.match(grip,/property bool rightClickTucks: false/);
assert.match(grip,/acceptedButtons: Qt.LeftButton \| \(rightClickTucks \? Qt.RightButton : Qt.NoButton\)/);
const interaction=shell.slice(shell.indexOf("        MediaDeckNameplateGrip {"),shell.indexOf("        Rectangle {",shell.indexOf("        MediaDeckNameplateGrip {")));
assert.match(interaction,/rightClickTucks: detached.closeReturnsToDock && !detached.stagedDockMap/);
const onPress=interaction.match(/onPressed: (.*)/)[1];
const onClick=interaction.match(/onClicked: ([\s\S]*?\n            \})/)[1];
const onRelease=interaction.match(/onReleased: (.*)/)[1];
const calls=[];
const input={Qt:{LeftButton:1,RightButton:2},rightClickTucks:true,detached:{
    nativeDockTracking:false,beginNativeMove(){calls.push("move")},
    tuckRequested(){calls.push("tuck")},notifyDockPointerReturn(){calls.push("return")}
}};
const run=(owner,button)=>vm.runInNewContext(`(${owner})({button:${button}})`,input);
for (const owner of [onPress,onRelease,onClick]) run(owner,1);
assert.deepEqual(calls.splice(0),["move","return"]);
for (const owner of [onPress,onRelease,onClick]) run(owner,2);
assert.deepEqual(calls.splice(0),["tuck"]);
input.detached.nativeDockTracking=true;
run(onClick,2);
input.detached.nativeDockTracking=false;
input.rightClickTucks=false;
run(onClick,2);
assert.deepEqual(calls,[]);
assert.match(q,/objectName: "mediaDeckReceiverNativeTuck"[\s\S]*?onTriggered: deck.closeDetachedModule\("receiver"\)/);
console.log("PASS detached nameplate right-click tucks without starting native drag, without parent access, and preserves Receiver X");

assert.match(q,/objectName: "mediaDeckReceiverLowerDeckRim"[\s\S]*?material: deck.housingMaterial/);
assert.match(q,/id: receiverJoint[\s\S]*?mainSpan: 13\s+smallSpan: 5\s+rodGap: 4\s+smallInnerSpan: 3/);
const arm=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckDockArm.qml"),"utf8");
assert.match(arm,/property int smallInnerSpan: 1/);
assert.match(arm,/width: Math.max\(1,Math.min\(arm.smallSpan - 1,arm.smallInnerSpan\)\)/);
