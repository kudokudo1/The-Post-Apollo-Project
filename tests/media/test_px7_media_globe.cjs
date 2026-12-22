const assert=require("node:assert/strict");
const fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const widgets=path.resolve(__dirname,"../../widgets");
const code=fs.readFileSync(path.join(widgets,"MediaDeckPx7OrbGeometry.js"),"utf8");
const orb=vm.runInNewContext(code.replace(/^\.pragma library/,"")
    +"\n({identity,reverseHome,rollMedia,mediaPlane,interpolate,point,viewFrame,viewVertex,viewPoint,shelfCamera,containsGlobePoint});");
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
assert.match(body,/source:parent\.modelData\.item\.artwork/);
assert.match(body,/physicalCassette: globe\.cassette/);
console.log("PX-7 globe: both exact media projections turn continuously through one shared edge");

const shell=fs.readFileSync(path.join(widgets,"MediaDeckPx7OrbGlass.qml"),"utf8");
assert.match(body,/maskEnabled:true; maskSource:apertureMask/);
assert.match(body,/c\.arc\(0,0,r,0,Math\.PI\*2\); c\.clip/);
assert.match(shell,/Orb\.viewVertex\(camera/);
const deck=fs.readFileSync(path.join(widgets,"MediaDeckW.qml"),"utf8");
assert.match(deck,/!deck\.px7TapeRackView && !reelTakeScreen\.item\.orbShowing/);
assert.match(deck,/rackItemHit\(tapeTrackList,point\)/);
assert.match(deck,/rackItemHit\(prepareLibraryCassette,point\)/);
assert.match(deck,/rackItemHit\(tapeSpineRow,point\)/);
const polesAngles=40;
for(const [axisX,axisY] of [[1,0],[0,1],[.6,.8]]) {
    let q=orb.identity(), previous=null;
    for(let i=0;i<=polesAngles;i++) {
        const camera=orb.viewFrame(q,r);
        for(const sign of [-1,1]) {
            const face=orb.shelfCamera(q,sign,r,.245);
            const cap=orb.viewVertex(camera,0,0,sign*.833*r);
            assert.ok(Math.hypot(cap.x,cap.y)<r);
            for(let j=0;j<28;j++) {
                const angle=j/28*2*Math.PI;
                for(const [radius,z] of [[.222,.765],[.939,.05],[.76,.245]]) {
                    const p=orb.viewVertex(camera,Math.cos(angle)*r*radius,Math.sin(angle)*r*radius,sign*r*z);
                    assert.ok(Math.hypot(p.x,p.y)<r);
                    const actual=orb.point(q,Math.cos(angle)*r*radius,Math.sin(angle)*r*radius,sign*r*z);
                    assert.ok(Math.abs(actual.z-p.z)<1e-8);
                }
            }
            for(const x of [-.685,.685]) for(const y of [-.645,.155]) {
                const p=orb.viewVertex(camera,r*x,r*y,sign*r*.262);
                assert.ok(Math.hypot(p.x,p.y)<r);
            }
            if(sign===1&&previous)
                assert.ok(Math.hypot(face.origin.x-previous.x,face.origin.y-previous.y)<4);
            if(sign===1) previous=face.origin;
        }
        q=orb.rollMedia(q,axisX*Math.PI*r*2/1.75/polesAngles,axisY*Math.PI*r*2/1.75/polesAngles,r);
    }
}
assert.equal(orb.containsGlobePoint(15,18,30),true);
assert.equal(orb.containsGlobePoint(30,1,30),false);
console.log("PX-7 globe: both raised poles, curved glass, beveled media, and rack hits stay within the fixed aperture");
