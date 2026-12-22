const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const C=vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckCordGeometry.js"),"utf8").replace(/^\.pragma.*$/m,""),C);
const p=(x,y)=>({x,y});
const d=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
const axis=(a,b)=>p((b.x-a.x)/d(a,b),(b.y-a.y)/d(a,b));
const dot=(a,b)=>a.x*b.x+a.y*b.y;
// Offscreen shared Ethernet pointer drag: one outlet seated, hand draws
// the loose head behind the seated one. The body is from actual painted
// control points before the new shaping pass, with a 300px retained lead.
const baseline={a:p(291.6,240),b:p(258.1321,243.2),c0:p(296.99226,240),
    c1:p(280.76672,234.01294),mid:p(274.20065,234.64075),c2:p(267.63457,235.26856),
    c3:p(262.00426,251.53343),slackSide:1};
const flip=r=>({a:r.b,b:r.a,mid:r.mid,c0:r.c3,c1:r.c2,c2:r.c1,c3:r.c0,slackSide:-r.slackSide});
for (const reverse of [false,true]) {
    const raw=reverse ? flip(baseline) : baseline;
    const a={point:raw.a,axis:axis(raw.a,raw.c0)},b={point:raw.b,axis:axis(raw.b,raw.c3)};
    const curve=C.softenReversedShoulder(raw,a,b,800,500);
    assert.equal(curve.length,3);
    assert.ok(d(curve[0].a,a.point)<1e-8 && d(curve[2].b,b.point)<1e-8);
    assert.ok(dot(axis(curve[0].a,curve[0].c0),a.axis)>.9999);
    assert.ok(dot(axis(curve[2].b,curve[2].c3),b.axis)>.9999);
    for (let i=0;i<2;i++) {
        const l=curve[i],r=curve[i+1];
        assert.ok(d(l.b,r.a)<1e-8);
        assert.ok(dot(axis(l.c3,l.b),axis(r.a,r.c0))>.9999);
    }
    assert.ok(Math.abs(C.routeLength(curve)-C.routeLength(raw))<1);
    const near=reverse ? curve[2] : curve[0];
    assert.ok(C.shoulderCurvature(near,reverse)<C.shoulderCurvature(raw,reverse)*.14);
}
const straight=C.solve(p(40,40),p(1,0),p(160,42),p(-1,0));
assert.equal(C.softenReversedShoulder(straight,{point:straight.a,axis:p(1,0)},
    {point:straight.b,axis:p(-1,0)},800,500),straight);
console.log("PASS round one loose-end reversal, continuous internal tangents, exact rear directions and unchanged stock");
