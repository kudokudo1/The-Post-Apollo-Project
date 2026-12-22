const assert=require("node:assert/strict");
const fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const widgets=path.resolve(__dirname,"../../widgets");
const code=fs.readFileSync(path.join(widgets,"MediaDeckPx7OrbGeometry.js"),"utf8");
const orb=vm.runInNewContext(code.replace(/^\.pragma library/,"")
    +"\n({identity,reverseHome,rollMedia,mediaPlane,interpolate,point});");
const r=100,steps=180,dx=Math.PI*r/1.75/steps;
for(const [axisX,axisY] of [[1,0],[0,1],[.6,.8]]) {
    let q=orb.identity(), prev=null;
    for(let i=0;i<=steps;i++) {
        const disc=orb.mediaPlane(q,1,r), tape=orb.mediaPlane(q,-1,r);
        assert.ok(Math.abs(disc.depth+tape.depth)<1e-9);
        assert.ok(Math.abs(disc.origin.x+tape.origin.x)<1e-9);
        assert.ok(Math.abs(disc.origin.y+tape.origin.y)<1e-9);
        if (prev) assert.ok(Math.abs(disc.depth-prev.depth)<.018);
        if(i===90) assert.ok(disc.alpha<1e-8 && tape.alpha<1e-8);
        if(i===0) assert.equal(disc.alpha,1);
        if(i===steps) assert.equal(tape.alpha,1);
        prev=disc;
        if(i<steps) q=orb.rollMedia(q,dx*axisX,dx*axisY,r);
    }
    const goal=orb.reverseHome();
    for(let i=0;i<=25;i++) {
        const f=orb.interpolate(q,goal,i/25);
        assert.ok(orb.mediaPlane(f,-1,r).depth>.999,"settling cannot re-cross the divider");
    }
}
const body=fs.readFileSync(path.join(widgets,"MediaDeckPx7MediaGlobe.qml"),"utf8");
assert.match(body,/source:globe\.disc\?\.artwork/);
assert.match(body,/physicalCassette: globe\.cassette/);
console.log("PX-7 globe: both exact media projections turn continuously through one shared edge");
