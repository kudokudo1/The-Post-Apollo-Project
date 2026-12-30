const assert=require("node:assert/strict"),S=require("../../widgets/SoulSnapGeometry.js")
const close=(a,b)=>assert.ok(Math.abs(a-b)<1e-6,`${a} != ${b}`)
const parallel={mode:2,angle:0,spacing:20};
let c=S.begin(parallel,[8,48],100,100);assert.deepEqual(c.point,[8,50]);assert.deepEqual(S.project(c,[79,80]),[79,50]);
c=S.begin({mode:2,angle:45,spacing:20},[45,55],100,100);const q=S.project(c,[90,60]);close(q[0]-q[1],c.point[0]-c.point[1]);
let hash=S.begin({mode:3,x:.5,y:.5,spacing:20},[44,46],100,100);assert.deepEqual(hash.point,[50,50]);assert.deepEqual(S.project(hash,[48,90]),[50,90]);assert.deepEqual(S.project(hash,[79,80]),[50,80]);
let radial=S.begin({mode:4,x:.5,y:.5,step:30},[50,50],100,100);const rp=S.project(radial,[70,60]);close((rp[1]-50)/(rp[0]-50),Math.tan(Math.PI/6));
assert.deepEqual(S.project(null,[11.25,9.75]),[11.25,9.75]);assert.equal(S.begin({mode:1},[4,7],10,10),null);
assert.deepEqual(S.calibrate(2,80,50,100,100,{spacing:32}),{angle:0,spacing:10});assert.deepEqual(S.calibrate(4,25,75,100,100,{step:30}),{x:.25,y:.75,step:30});assert.equal(S.calibrate(2,-1,0,100,100,{}),null);
assert.equal(S.guideSegments({mode:4,x:.5,y:.5,step:30},100,100,[0,0,100,100],1).length,12);
assert.ok(S.guideSegments({mode:2,angle:90,spacing:4},1000000,1000000,[0,0,1000000,1000000],.01).length<=256);
console.log("SOUL_SNAP_GEOMETRY_PASS actual calibrated line/ray projection, locked gesture, bounded visual geometry, Off identity");
