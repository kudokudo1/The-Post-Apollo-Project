const assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const root=path.join(__dirname,"../..");
function get(p){return fs.readFileSync(path.join(root,p),"utf8");}
const rail=vm.runInNewContext(get("widgets/MediaDeckConnectedRail.js").replace(/^\.pragma library/,"")+"\n({outwardLimit,pairBedWidth})");
const ratio=886/840, min=360;
for(const [width,center,open,closed] of [[1000,500,438,480],[820,410,381,420]]) {
    const fits=w=>w*ratio+8<=Math.min(center-4,width-4-center);
    // Representative compact receiver changes leave the same viewport;
    // the old fixed preferred closed width reports NO ROOM.
    assert.equal(fits(closed),false);
    for(const preferred of [open,closed,open]) {
        const w=rail.pairBedWidth(preferred,min,center,width,16,4,ratio,true);
        assert.ok(w>=min && fits(w));
    }
}
assert.equal(rail.pairBedWidth(440,min,300,600,16,4,ratio,true),440);
assert.equal(rail.pairBedWidth(440,min,500,1000,16,4,ratio,false),440);
assert.equal(rail.outwardLimit(120,0,390,1000,4,-1,112),0);
assert.equal(rail.outwardLimit(120,112,390,1000,4,-1,112),112);
assert.equal(rail.outwardLimit(580,100,390,1000,4,1,112),26);
const qml=get("widgets/MediaDeckW.qml");
assert.match(qml,/keyboardEjectClearTop:[\s\S]*recorderCassetteExitBottom[\s\S]*px7MiniDisc/);
assert.match(qml,/instrumentPairFits: keyboardDirectSeat/);
assert.match(qml,/keyboardLeftOnOutput - px1OutwardPaintRoom/);
assert.match(qml,/id: px1RailGrip[\s\S]*heldNote/);
console.log("PASS receiver-open/closed fit boundary, actual output limits and retained cassette sweep");
