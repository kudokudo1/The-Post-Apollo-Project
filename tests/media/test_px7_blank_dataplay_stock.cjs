const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const {resolve}=require("node:path");
const read=f=>fs.readFileSync(resolve(__dirname,"../..",f),"utf8");
const Disc={};
vm.runInNewContext(read("components/Px7MiniDisc.js").replace(/^\.pragma library/m,""),Disc);
const qml=read("widgets/MediaDeckPx7MiniDisc.qml");
const deck=read("widgets/MediaDeckW.qml");
function chunk(a,b) {
    const i=qml.indexOf(a);const j=qml.indexOf(b,i);
    assert(i>=0&&j>i,[a,b]);return qml.slice(i,j);
}
const screen={width:1024,height:768};
const c={Disc,ready:true,mechanismClear:true,transportIdle:true,pending:null,loaded:null,recording:false,
    output:screen, pixelsPerMm:1.5, portOnOutput:{x:260,y:480,width:135,height:8}, opticalPreview:false,opticalIntakeReady:true,
    outputReady:true,playing:false,formatBlocked:false,status:"",
    stop:()=>{}, command(){throw new Error("Blank must not open audio or Optical imports");},
    Qt:{point:(x,y)=>({x,y})},
    portable:{token:null,parkedOutput:null,acceptsSeat:false,portableGrabActive:false,
        park(token,p,origin,up,turns,cut){ if (!token || this.token)return false; this.token=token;this.pose={...p,width:token.width,height:token.height};this.parkedOutput=screen;this.departure={origin,cut};return true;},
        retire(token){if (this.token!==token)return false;this.token=null;return true;}}
};
Object.defineProperties(c,{
    occupied:{get:()=>!!(c.loaded||c.pending||c.portable.token)},
    blank:{get:()=>Disc.isBlank(c.loaded)?c.loaded:null},
    blankDataPlayStockState:{get:()=>Disc.isBlankDataPlay(c.loaded)?"seated":Disc.isBlankDataPlay(c.portable.token)?"out":"stock"},
    canUseDataPlayStock:{get:()=>c.ready&&c.mechanismClear&&c.transportIdle&&!c.pending&&!c.loaded&&!c.portable.portableGrabActive&&(c.blankDataPlayStockState==="out"||!c.occupied)}
});
vm.runInNewContext(chunk("    function useDataPlayStock(","    function canRecord(")
  +chunk("    function canPlay(","    function play(")
  +chunk("    function eject(","    function returnOptical(")
  +chunk("    function canSeat()","    function interruptOwnedCapture()"),c);
assert.equal(c.useDataPlayStock(),true);
const exact=c.portable.token;
assert.equal(exact.kind,"blank-dataplay");assert.equal(exact.id,"px7-stock:blank-dataplay");
assert(Object.isFrozen(exact));assert(!("uri" in exact));assert(!("codec" in exact));
assert.equal(Disc.isDataPlay(exact),false);assert.equal(Disc.isBlank(exact),false);
assert.equal(Disc.same(exact,{kind:"blank-dataplay"}),false);
assert.equal(Disc.valid(Object.freeze({...exact,uri:"file:///fake.aac"})),false);
assert.equal(c.canSeatOptical(),false);
c.portable.pose.y=463;
c.finishPx7CartridgeDrop(true);
assert.equal(c.loaded,exact);assert.equal(c.portable.token,null);
assert.equal(c.useDataPlayStock(),false);assert.equal(c.canPlay(),false);
assert.match(qml,/function canRecord\(\)[\s\S]*?!!blank/);
assert.equal(c.eject(),true);assert.equal(c.portable.token,exact);
c.portable.portableGrabActive=true;assert.equal(c.useDataPlayStock(),false);
c.portable.portableGrabActive=false;assert.equal(c.useDataPlayStock(),true);
assert.equal(c.portable.token,null);assert.equal(c.blankDataPlayStockState,"stock");
c.portable.token=Disc.blank(1); assert.equal(c.useDataPlayStock(),false);
assert.match(qml,/button===Qt.LeftButton && !reader.hasCart\) reader.issueBlank\(\)/);
assert.match(deck,/objectName: "mediaDeckPx7BlankDataPlayStock"[\s\S]*?onTriggered: px7MiniDisc.useDataPlayStock\(\)/);
assert.match(read("components/Px7FormatExamples.js"),/id:"blank-dataplay".*PHYSICAL STOCK \/ NO AUDIO/);
assert.match(read("assets/media/dataplay-blank.svg"),/>BLANK DATAPLAY<.*>NO AUDIO</s);
console.log("DataPlay exact blank set-out, physical seat/eject/return, zero playback or import entitlement");

// The last stock comes out even if less than the original 20px
// clearance is left; both paths preserve the same cartridge identity.
const height=Disc.blankDataPlay(c.pixelsPerMm).height;
c.portOnOutput.y=screen.height-height-9;
c.portable.token=null;
assert.equal(c.setOutGlassStock("stock:blank-dataplay"),true);
assert.equal(c.portable.pose.y+height,screen.height);
const last=c.portable.token;
assert.equal(c.setOutGlassStock("stock:blank-dataplay"),false);
c.portable.retire(last);
c.loaded=last;
c.portOnOutput.y=screen.height-8;
assert.equal(c.eject(),true);
assert.equal(c.portable.token,last);
assert.equal(c.loaded,null);
assert.equal(c.portable.pose.y+height,c.portOnOutput.y-12);

const a=deck.indexOf("                function cartridgeFaceHit(");
const b=deck.indexOf("                function canSetOutCartridge(",a);
const projection={a:.89,b:.3,c:-.28,d:.74,x:13,y:-10};
const hit={width:160,discCenterY:80,discProjection:projection,
    cartridgeSize:()=>({width:33,height:25}),cartridgeShelfOffset:()=>25};
vm.runInNewContext(deck.slice(a,b),hit);
const project=(x,y)=>({x:80+projection.x+projection.a*x+projection.c*y,
    y:80+projection.y+projection.b*x+projection.d*y});
assert.equal(hit.cartridgeFaceHit("stock:blank-dataplay",project(15,36)),true);
assert.equal(hit.cartridgeFaceHit("stock:blank-dataplay",project(32,36)),false);
assert.match(deck,/return takeMenu\.cartridgeFaceHit\(takeMenu\.frontCartridge,point\)/);
console.log("PX-7 last cartridge: exact stock/eject near edge; right-click follows visible tilted face");

// With a usable mouth this really emerges from below the face, not a
// teleport out of the glass. A covered mouth does not trap stock.
c.portable.retire(last);
c.portOnOutput.y=480;
assert.equal(c.setOutGlassStock("stock:blank-dataplay",{x:327,y:480}),true);
const out=c.portable.token;
assert.equal(c.portable.departure.cut,480);
assert.equal(c.portable.departure.origin.y+out.height,480);
assert.equal(c.portable.pose.y,500);
c.portable.retire(out);
c.transportIdle=false;
c.mechanismClear=false;
c.pending={op:"play"};
assert.equal(c.setOutGlassStock("stock:blank-dataplay",{x:327,y:480}),true);
assert.equal(c.portable.token.id,"px7-stock:blank-dataplay");
assert.equal(c.portable.departure.cut,undefined);
assert.equal(c.setOutGlassStock("stock:blank-dataplay",{x:327,y:480}),false);
c.portable.retire(c.portable.token);
c.loaded=Disc.blank(c.pixelsPerMm);
assert.equal(c.setOutGlassStock("stock:blank-dataplay",{x:327,y:480}),false);
assert.equal(c.portable.token,null);
assert.match(deck,/px7MiniDisc\.setOutGlassStock\(entry,deck\.recorderDiscExit\(moduleFace\)\)/);
console.log("DataPlay glass stock exits from the socket, and does not inherit transport/feed guards or duplicate custody");
