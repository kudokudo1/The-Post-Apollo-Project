// Reversible in-plane hinge study, not mounted in MediaDeckW.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const instrument = fs.readFileSync(path.join(__dirname,"../../../widgets/MediaDeckInstrumentShape.js"),"utf8");
const n=(name)=>Number(instrument.match(new RegExp("var "+name+" = (\\d+)"))[1]);
const geometry={deckWidth:n("deckWidth"),caseWidth:n("caseWidth"),leverWidth:n("leverWidth"),caseDepth:n("caseDepth"),
    gap:38,tabDepth:17,tabLength:56,tabInset:13,pad:4};
function bounds(points) {
    const l=Math.min(...points.map(p=>p.x)),r=Math.max(...points.map(p=>p.x));
    const t=Math.min(...points.map(p=>p.y)),b=Math.max(...points.map(p=>p.y));
    return {l,r,t,b};
}
function rect(x0,y0,x1,y1) {return [[x0,y0],[x1,y0],[x1,y1],[x0,y1]];}
function angle(openFraction,dir) { return -dir * 90 * (1-openFraction); }
function rotate(points,degree,pivotX,pivotY) {
    const a=degree*Math.PI/180,s=Math.sin(a),c=Math.cos(a);
    return points.map(([x,y])=>({x:pivotX+x*c-y*s,y:pivotY+x*s+y*c}));
}
function wing(keybed,openFraction,dir,hingeY=0) {
    const ratio=keybed/geometry.deckWidth;
    const width=geometry.leverWidth*ratio, height=geometry.caseDepth*ratio;
    const corner=dir*geometry.gap/2;
    const rotation=angle(openFraction,dir);
    const body=rotate(rect(0,0,width*dir,height),rotation,corner,hingeY);
    const tab=rotate(rect(-dir*geometry.tabDepth,geometry.tabInset,0,geometry.tabInset+geometry.tabLength),rotation,corner,hingeY);
    return {width,height,corner,rotation,body,tab};
}
for (const k of [400,520]) {
    const stowed=wing(k,0,1), open=wing(k,1,1);
    assert.ok(Math.abs(bounds(stowed.body).b)<1e-8);
    assert.ok(Math.abs(bounds(stowed.tab).b-geometry.tabDepth)<1e-8);
    assert.equal(bounds(open.tab).l,2);
    assert.ok(Math.abs(bounds(open.body).b-open.height)<1e-8);
    let far=0;
    for(let i=0;i<=900;i++){
        const l=wing(k,i/900,-1),r=wing(k,i/900,1);
        const left=bounds([...l.body,...l.tab]),right=bounds([...r.body,...r.tab]);
        assert.ok(right.l-left.r>=4-1e-8,"wings + opener caps must never cross");
        assert.ok(left.b<=open.height+1e-8 && right.b<=open.height+1e-8);
        assert.ok(Math.abs(left.l+right.r)<1e-8 && Math.abs(left.r+right.l)<1e-8);
        far=Math.max(far,right.r);
    }
    assert.ok(Math.abs(far-(Math.hypot(open.width,open.height)+geometry.gap/2))<0.001);
    const outputMin=2*Math.ceil(far+geometry.pad), swingExtra=far-bounds(open.body).r;
    const chassis=k===400?360:520;
    assert.ok(2*open.height+geometry.gap<=chassis);
    console.log(`${k}px keys on ${chassis}px Hi-Fi · stowed clear width ${(2*open.height+geometry.gap).toFixed(1)} · ${outputMin}px min centered output · ${swingExtra.toFixed(1)}px extra outward reach per side`);
    // On a current lower berth where the fixed mouth forces the deck to sit
    // below the lip by even one full cap, a tab no longer touches that lip.
    // Hiding the body would require a new chassis/rail bridge, not a z change.
    assert.ok(bounds(wing(k,0,1,geometry.tabDepth+1).body).b>geometry.tabDepth);
}
console.log("PASS fixed mirrored pivots, independent module-owned buttons, whole-body circular sweep and side clearance at both widths");
module.exports={geometry,wing,bounds};
