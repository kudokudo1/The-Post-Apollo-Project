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
        park(token,p){ if (!token || this.token)return false; this.token=token;this.pose={...p,width:token.width,height:token.height};this.parkedOutput=screen;return true;},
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
