const assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const root=path.resolve(__dirname,"../..");
const read=f=>fs.readFileSync(path.join(root,f),"utf8");
const C={};vm.runInNewContext(read("widgets/MediaDeckPortableOrientation.js").replace(/^\.pragma library\n/,""),C);
const eq=(a,b)=>assert.ok(Math.abs(a-b)<1e-8,`${a} != ${b}`);
const p=(x,y)=>({x,y});
let motion=C.startingMotion(180);
motion=C.followMotion(motion,p(15,0));eq(motion.angle,90);
assert.equal(C.followMotion(motion,p(16,0)),motion);
motion=C.followMotion(motion,p(-15,0));eq(motion.angle,-90);
const points=[[0,0],[60,76],[30,15],[25,30]];
for (const angle of [0,45,90,135,180,-90,-45]) {
    for (const [x,y] of points) {
        const hand=p(300,400), origin=C.originAt(hand,p(x,y),angle);
        const actual=C.worldPoint(origin,p(x,y),angle);
        eq(actual.x,hand.x);eq(actual.y,hand.y);
    }
    const b=C.bounds(60,76,angle), clamped=C.clampOrigin(p(-200,900),60,76,angle,800,600);
    eq(clamped.x+b.left,0);eq(clamped.y+b.bottom,600);
    assert.ok(clamped.x+b.right<=800 && clamped.y+b.top>=0);
}
eq(C.guidedAngle(-100,0,12,40,12),0);
eq(C.guidedAngle(-100,0,40,40,12),-100);
const rects=[[3,2,47,4],[2,4,49,6],[2,6,51,8],[2,8,53,10],[2,10,56,17],[2,17,57,20],[5,20,57,34],[2,34,57,71],[4,71,57,74]];
for(let angle=-180;angle<=180;angle+=5) {
    const rows=C.inputRows(rects,p(200,200),angle,76);
    assert.ok(rows.length&&rows.length<=200);
    const x=Math.min(...rows.map(r=>r.x)),y=Math.min(...rows.map(r=>r.y));
    if(angle%90!==0) assert.ok(!rows.some(r=>r.x<=x&&r.x+r.width>x&&r.y===y));
}
const trailing=rects.map(([l,t,r,b])=>[l,Math.max(0,t-60),r,b-60]).filter(b=>b[3]>b[1]);
const seated=C.inputRows(trailing,p(100,100),-180,16);
assert.ok(seated.length && seated.every(r=>r.y>=84&&r.y+r.height<=100));
const lead=C.worldPoint(p(130,100),p(30,0),-180);
eq(lead.x,100);eq(lead.y,100);
assert.match(read("widgets/MediaDeckVisualPatchRegistry.qml"),/return Orientation.followMotion\(previous, delta\)/);
const card=read("widgets/ApolloSongLooseSaveCard.qml");
assert.match(card,/!atFeedAngle\(grip.rotation\)/);
assert.match(card,/readonly property real feedAngle: -180/);
assert.match(card,/onVisuallySeatedChanged: if \(!visuallySeated\) releaseStorage\(\)/);
assert.match(card,/dropped && window.looseLayerState.allowsWorkDrop && window.tryVisualSeat\(\)/);
console.log("PASS exact held contact, course/reversal, guided seat, clamped bounds and transformed scan rows");
