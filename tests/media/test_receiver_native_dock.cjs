const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const q=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const part=(a,b)=>q.slice(q.indexOf(a),q.indexOf(b,q.indexOf(a)));
const c={menuOpen:true,receiverBayOpen:true,receiverDetached:false,receiverPreferredHeight:70,
    pxNativeDetachAvailable:true,plugDragLayer:{},pendingNativeDockMap:"",
    receiverMotion:{ready:true}, receiverSection:{width:412,height:73},
    receiverNativeHost:{status:1},Loader:{Error:3},sharedJackScale:.78,
    begun:null, screen:{width:1500,height:900}};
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
const item={mapToItem:(host,x,y)=>({x:x+3,y:y+4})};
c.receiverNativeOwner={hasExactOriginOn:()=>true,pointOnOutput:(at)=>({x:at.x+200,y:at.y+300})};
const real=c.receiverOutputPoint(item,15,20);
assert.equal(real.x,218); assert.equal(real.y,324);
c.receiverNativeOwner.hasExactOriginOn=()=>false;
assert.equal(c.receiverOutputPoint(item,15,20),null,"does not fabricate unverified native coordinates");
const mouse=part("        id: receiverBayKey","        id: sideMixerKey");
assert.match(mouse,/acceptedButtons: Qt.LeftButton \| Qt.MiddleButton/);
assert.match(mouse,/event.button===Qt.RightButton\) deck.toggleNativeReceiver\(\);\s+else deck.toggleReceiverBay\(\)/);
assert.match(q,/px2NativeHost.item, receiverNativeHost.item\]/);
assert.match(q,/text: "RECEIVER DOCK"/);
assert.match(q,/id: receiverDeviceFace[\s\S]*?parent: deck.receiverNativeOwner\?\.faceHost/);
assert.match(q,/const p=item.mapToItem\(deck.contentItem,x,y\);/);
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
