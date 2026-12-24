const assert=require("node:assert/strict");
const fs=require("node:fs");
const {resolve}=require("node:path");
const vm=require("node:vm");
const read=f=>fs.readFileSync(resolve(__dirname,"../..",f),"utf8");
const Disc={};
vm.runInNewContext(read("components/Px7MiniDisc.js").replace(/^\.pragma library/m,""),Disc);
const code=read("widgets/MediaDeckPx7MiniDisc.qml");
const i=code.indexOf("    function canSeat("),j=code.indexOf("    function interruptOwnedCapture()",i);
assert(i>=0&&j>i);
const screen={width:1280,height:850};
const compact={x:190,y:512,width:118,height:8};
const broad={x:180,y:585,width:183,height:8};
function aligned(token, mouth, depth) {
    return {x:mouth.x+(mouth.width-token.width)/2,y:mouth.y-depth*token.height,width:token.width,height:token.height};
}
for(const [mouth,scale] of [[compact,1.15],[broad,1.62]]) {
    const blank=Disc.blank(scale);
    const p=aligned(blank,mouth,.82);
    assert.equal(Disc.entrance(blank,p,mouth),false,"reproduces old false negative");
    assert.equal(Disc.px7FeedEntrance(blank,p,mouth),true);
    assert.equal(Disc.px7FeedEntrance(blank,aligned(blank,mouth,1),mouth),true,"flush trailing edge still inserts");
    assert.equal(Disc.px7FeedEntrance(blank,aligned(blank,mouth,1.2),mouth),false,"not arbitrarily far above mouth");
    assert.equal(Disc.px7FeedEntrance(blank,aligned(blank,mouth,-.2),mouth),false,"not below approach");
    assert.equal(Disc.px7FeedEntrance(blank,{...p,x:p.x+19},mouth),false);
    assert.equal(Disc.px7FeedEntrance(blank,p,{...mouth,width:blank.width-1}),false);
    assert.equal(Disc.px7FeedEntrance({...blank},p,mouth),false);
    assert.equal(Disc.px7FeedEntrance(Object.freeze({...blank,kind:"wrong-format"}),p,mouth),false);
    const c={Disc,output:screen,portOnOutput:mouth,ready:true,mechanismClear:true,transportIdle:true,
        pending:null,loaded:null,opticalPreviewOwner:null,canSeatOptical:()=>false,encoderAvailable:false,
        command(){throw Error("A blank must not launch a player or encoder");},
        portable:{token:blank,pose:p,parkedOutput:screen,acceptsSeat:false,
            retire(expected){if(this.token!==expected)return false; this.token=null; return true;}}};
    vm.runInNewContext(code.slice(i,j),c);
    for(const key of ["ready","mechanismClear","transportIdle"]) {
        c[key]=false;c.finishPx7CartridgeDrop(true);assert.equal(c.loaded,null);c[key]=true;
    }
    c.portable.parkedOutput={...screen};c.finishPx7CartridgeDrop(true);
    assert.equal(c.loaded,null);c.portable.parkedOutput=screen;
    c.loaded={};c.finishPx7CartridgeDrop(true);assert.equal(c.portable.token,blank);c.loaded=null;
    c.pending={};c.finishPx7CartridgeDrop(true);assert.equal(c.loaded,null);c.pending=null;
    c.portable.acceptsSeat=true;c.portable.pose={...p,x:p.x+19};
    c.finishPx7CartridgeDrop(true);assert.equal(c.loaded,null,"old hover cannot override fresh rejection");
    c.portable.pose=p;c.finishPx7CartridgeDrop(false);assert.equal(c.loaded,null);
    const original=c.portable.retire;c.portable.retire=()=>false;
    c.finishPx7CartridgeDrop(true);assert.equal(c.loaded,null,"failed custody transfer does not seat");
    c.portable.retire=original;
    assert.equal(c.portable.acceptsSeat,false);
    c.finishPx7CartridgeDrop(true);
    assert.equal(c.loaded,blank,"release seats the exact blank without an extra click or hover");
    assert.equal(c.portable.token,null);
    assert.equal(c.status,"ATRAC1 ENCODER UNAVAILABLE","mechanical seat and recorder capability remain distinct");
}
assert.match(code,/onPoseReleased: commit => reader.finishPx7CartridgeDrop\(commit,portable\)/);
const loose=read("widgets/MediaDeckLooseCassette.qml");
assert.match(loose,/onReleased: mouse => \{\s*if \(dragged\) window.move\(mapToItem\(window.contentItem,mouse.x,mouse.y\)\);\s*window.finish\(dragged\);/);
console.log("PX-7 blank releases at deep/flush seat, fresh exact custody, no signal");
