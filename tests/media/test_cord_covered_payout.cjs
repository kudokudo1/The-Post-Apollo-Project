const fs=require("node:fs"),vm=require("node:vm"),assert=require("node:assert/strict"),path=require("node:path");
const read=n=>fs.readFileSync(path.resolve(__dirname,"../../widgets",n),"utf8");
const g={};vm.runInNewContext(read("MediaDeckCordGeometry.js").replace(/^\.pragma library/,""),g);
const p=(x,y)=>({x,y});
for (const scale of [.4,.8,1,1.2]) {
 const initial=100,anchor=p(200,250);
 let length=initial;
 for(const hand of [p(210,255),p(255,250),p(299,250),p(305,250)]) {
   length=g.manualPayoutReach(initial,length,Math.hypot(hand.x-anchor.x,hand.y-anchor.y),900,600,scale);
   assert.equal(length,initial);
 }
 const hand=p(500,250);
 length=g.manualPayoutReach(initial,length,300,900,600,scale);
 assert.equal(length,300);
 for(let n=0;n<200;n++) assert.equal(g.manualPayoutReach(initial,length,300,900,600,scale),length);
 assert.equal(g.manualPayoutReach(initial,length,60,900,600,scale),length);
 assert.ok(g.manualPayoutReach(initial,length,100000,900,600,scale)<=g.outputLeadLimit(900,600,scale));
 for(const b of [p(320,250),p(280,320),p(200,400),p(130,300)]) {
   const aEnd={point:anchor,axis:p(0,1)},bEnd={point:b,axis:p(0,-1)};
   const budget=g.visibleLeadLength(anchor,b,length,true,true,scale);
   const route=g.sharedLay(aEnd,bEnd,.3,budget,900,600,1);
   assert.equal(route.a,anchor); assert.equal(route.b,b);
   assert.ok(Number.isFinite(g.routeLength(route)));
   assert.ok(Math.abs(g.routeLength(route)-budget)<3);
 }
}
const core=read("MediaDeckApolloSongCord.qml");
assert.match(core,/manualPayout = lead.allowManualPayout && mate.hasClaim && lead.known\(farEnd\)/);
assert.match(core,/const anchored = dragLeadLength > .1 && mate.hasClaim && lead.known\(remoteEnd\)/);
assert.match(core,/const fixed = mate.fitted && mate.paintHead \? mate.seatedPaintFrame.junction : remoteEnd.point/);
assert.match(core,/return Cord.sharedLay\(aEnd,bEnd,tension,paintLayLength/);
assert.doesNotMatch(core,/if \(!continuousLay\) return r/);
assert.match(read("MediaDeckUsbCStorageLead.qml"),/allowManualPayout: false/);
console.log("PASS covered and exposed anchors share lay, ordinary taut payout remains bounded, captive lead opt-out");
