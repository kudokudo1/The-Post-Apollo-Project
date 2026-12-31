const assert=require("node:assert/strict"),S=require("../../widgets/SoulSnapGeometry.js")
const close=(a,b)=>assert.ok(Math.abs(a-b)<1e-6,`${a} != ${b}`)
const parallel={mode:2,angle:0,spacing:20};
let c=S.begin(parallel,[8,48],100,100);assert.deepEqual(c.point,[8,48]);assert.deepEqual(S.project(c,[79,80]),[79,48]);
c=S.begin({mode:2,angle:45,spacing:20},[45,55],100,100);assert.deepEqual(c.point,[45,55]);const q=S.project(c,[90,60]);close(q[0]-q[1],c.point[0]-c.point[1]);
let hash=S.begin({mode:3,x:.5,y:.5,spacing:20},[44,46],100,100);assert.deepEqual(hash.point,[50,50]);assert.deepEqual(S.project(hash,[48,90]),[50,90]);assert.deepEqual(S.project(hash,[79,80]),[50,80]);
let radial=S.begin({mode:4,x:.5,y:.5,step:30},[50,50],100,100);const rp=S.project(radial,[70,60]);close((rp[1]-50)/(rp[0]-50),Math.tan(Math.PI/6));
assert.deepEqual(S.project(null,[11.25,9.75]),[11.25,9.75]);assert.equal(S.begin({mode:1},[4,7],10,10),null);
assert.deepEqual(S.calibrate(2,80,50,100,100,{spacing:32}),{angle:0,spacing:10});assert.deepEqual(S.calibrate(4,25,75,100,100,{step:30}),{x:.25,y:.75,step:30});assert.ok(S.calibrate(2,-1,0,100,100,{}));assert.equal(S.calibrate(2,-100000001,0,100,100,{}),null);
assert.equal(S.guideSegments({mode:4,x:.5,y:.5,step:30},100,100,[0,0,100,100],1).length,12);
assert.ok(S.guideSegments({mode:2,angle:90,spacing:4},1000000,1000000,[0,0,1000000,1000000],.01).length<=256);
console.log("SOUL_SNAP_GEOMETRY_PASS actual calibrated line/ray projection, locked gesture, bounded visual geometry, Off identity");
const circle={mode:5,points:[[.5,.5],[.6,.5]]};
const cc=S.begin(circle,[72,51],100,100);close(cc.curve.r,20);const path=S.projectPath(cc,[50,75]);assert.ok(path.length>3);for(const p of path)close(Math.hypot(p[0]-50,p[1]-50),20);
const arc={mode:7,points:[[.2,.5],[.5,.2],[.8,.5]]},fit=S.circleFit(arc.points,100,100);close(fit.r,30);close(fit.o[0],50);close(fit.o[1],50);const ac=S.begin(arc,[20,50],100,100),ap=S.projectPath(ac,[80,50]);assert.ok(ap.length>5);assert.ok(ap.some(p=>p[1]<21));for(const p of ap)close(Math.hypot(p[0]-50,p[1]-50),30);
assert.equal(S.calibrationValue(7,[[0,0],[.5,.5],[1,1]],100,100),null);assert.equal(S.calibrationValue(8,[[0,0],[0,0]],100,100),null);
const perspective={mode:8,points:[[.1,.2],[.9,.2],[.5,.9]]},pc=S.begin(perspective,[50,50],100,100);const pp=S.project(pc,[72,34]);close((pp[0]-50)*(-30)-(pp[1]-50)*40,0);const pp2=S.project(pc,[10,90]);close((pp2[0]-50)*(-30)-(pp2[1]-50)*40,0);
for(const s of [circle,arc,perspective])assert.ok(S.guideSegments(s,100,100,[0,0,100,100],2).length>0);
console.log("SOUL_SNAP_CURVES_PERSPECTIVE_PASS");

const room={mode:9,x:.5,y:.35},rh=S.begin(room,[40,70],100,100);assert.deepEqual(rh.point,[40,70]);assert.deepEqual(S.project(rh,[90,72]),[90,70]);
const rv=S.begin(room,[40,70],100,100);assert.deepEqual(S.project(rv,[41,95]),[40,95]);
const rr=S.begin(room,[60,70],100,100),rp2=S.project(rr,[50,35]);close(rp2[0],50);close(rp2[1],35);assert.deepEqual(rr.point,[60,70]);
const floor=S.guideSegments(room,100,100,[0,0,100,100],2),rows=floor.filter(s=>Math.abs(s[0][1]-s[1][1])<1e-6).map(s=>s[0][1]).sort((a,b)=>a-b);
assert.ok(rows.includes(35)&&rows.includes(100)&&rows.length>5);assert.ok(rows.at(-1)-rows.at(-2)>rows[2]-rows[1]);
assert.ok(floor.length<256);assert.deepEqual(S.calibrate(9,23,42,100,100),{x:.23,y:.42});
console.log("SOUL_ROOM_HORIZON_NATIVE_GEOMETRY_PASS");
const guide=(mode,value)=>S.guideSegments({mode,...value},300,300,[0,0,300,300],1);
const circleSaved={points:[[.5,.5],[.6,.5]]};
const movingCenter=S.tentativeCalibration(5,[],[.35,.35],2,300,300,circleSaved);
assert.deepEqual(movingCenter.points[0],[.35,.35]);assert.ok(guide(5,movingCenter).length>30);
const movingRadius=S.tentativeCalibration(5,[[.35,.35]],[.55,.35],2,300,300,circleSaved);
assert.deepEqual(movingRadius,S.calibrationValue(5,[[.35,.35],[.55,.35]],300,300));
assert.notDeepEqual(guide(5,movingCenter),guide(5,movingRadius));
const arcSaved={points:[[.25,.5],[.5,.25],[.75,.5]]};
for(const [placed,hover] of [[[],[.2,.5]],[[[.2,.5]],[.5,.2]],[[[.2,.5],[.5,.2]],[.8,.5]]]){
    const v=S.tentativeCalibration(7,placed,hover,3,300,300,arcSaved);
    assert.ok(v&&guide(7,v).length>0);assert.deepEqual(v.points.slice(0,placed.length+1),placed.concat([hover]));
}
assert.equal(S.tentativeCalibration(7,[[.2,.5],[.5,.5]],[.8,.5],3,300,300,arcSaved),null);
const manyPoints=[[.1,.1],[.9,.1],[.2,.6],[.8,.6],[.5,.5]];
for(let i=0;i<manyPoints.length;i++){
    const v=S.tentativeCalibration(8,manyPoints.slice(0,i),manyPoints[i],0,300,300,{points:[[.2,.2],[.8,.2]]});
    assert.deepEqual(v.points,manyPoints.slice(0,i+1));assert.ok(guide(8,v).length>0);
}
assert.equal(S.distinctPerspectivePoint(manyPoints,[.1,.1],300,300),false);
assert.ok(S.calibrationValue(8,[[.1,.5],[.5,.5],[.9,.5]],300,300)); // horizon points are legitimate
const packed=Array.from({length:256},(_,i)=>[(i%16+1)/17,(Math.floor(i/16)+1)/17]);
const crowded=S.calibrationValue(8,packed,300,300);assert.ok(crowded);
assert.equal(S.distinctPerspectivePoint(packed,[0,0],300,300),false);
const lines=guide(8,crowded);assert.ok(lines.length<=1024&&lines.length>=768);
assert.ok(packed.every(p=>lines.some(s=>Math.hypot(s[0][0]-p[0]*300,s[0][1]-p[1]*300)<1e-5)));
console.log("SOUL_SNAP_LIVE_PREVIEW_UNLIMITED_POINTS_PASS");
assert.deepEqual(S.calibrationPoint(-50,120,100,100),[-.5,1.2]);
for(const mode of [2,3,4,9])assert.ok(S.calibrate(mode,-50,40,100,100,{}));
const offpageCircle={mode:5,points:[[-100,.5],[.5,.5]]};
const clippedCircle=S.guideSegments(offpageCircle,300,300,[0,0,300,300],2);
assert.ok(clippedCircle.length>0);
assert.ok(clippedCircle.every(s=>s.every(p=>p.every(v=>Number.isFinite(v)&&v>=-1e-6&&v<=300+1e-6))));
const offpageArc={mode:7,points:[[-.5,.6],[.5,.2],[1.5,.6]]};
assert.ok(S.guideSegments(offpageArc,300,300,[0,0,300,300],1).length>0);
const offpagePoint={mode:8,points:[[-.5,.5],[1.5,.5],[.5,-.5],[.5,1.5]]};
assert.ok(S.guideSegments(offpagePoint,300,300,[0,0,300,300],1).length>0);
const offpageRoom={mode:9,x:.5,y:-.25};
assert.ok(S.guideSegments(offpageRoom,300,300,[0,0,300,300],1).length>0);
const offpageStroke=S.begin(offpagePoint,[150,150],300,300);
const offpageProjected=S.project(offpageStroke,[260,160]);assert.ok(offpageProjected.every(v=>v>=0&&v<=300));
assert.equal(S.calibrationPoint(-100000001,0,100,100),null);
console.log("SOUL_SNAP_OFFPAGE_LOGICAL_GEOMETRY_PASS");
const poles=[[-.15,.5],[1.15,.5],[.5,-.15],[.5,1.15]],center=[.5,.5];
const curvedFour={mode:8,kind:"four",points:poles},curvedFive={mode:8,kind:"five",points:[...poles,center]};
for(const row of [curvedFour,curvedFive]){
    assert.ok(S.curvedCalibrationValue(row.kind,row.points,300,300));
    const segments=guide(8,row);
    assert.ok(segments.length>150&&segments.length<=1024);
    assert.ok(segments.every(s=>s.every(p=>p.every(v=>v>=-1e-6&&v<=300+1e-6))));
    for(let n=0;n<row.points.length;n++){
        const v=S.tentativeCurvedCalibration(row.kind,row.points.slice(0,n),row.points[n],300,300,{points:row.points});
        assert.deepEqual(v,row.kind==="four"?{points:poles}:{points:[...poles,center]});
    }
}
assert.equal(S.curvedCalibrationValue("four",[[0,0],[1,0],[0,.2],[1,.2]],300,300),null);
assert.notDeepEqual(guide(8,curvedFour),guide(8,curvedFive));
const raw=[100,90],docPoles=poles.map(p=>p.map(x=>x*300));
for(const pair of [[docPoles[0],docPoles[1]],[docPoles[2],docPoles[3]]]){
    const ref=S.poleCurve(pair[0],pair[1],raw,300,300).curve;
    assert.ok(ref);
    const t=Math.atan2(raw[1]-ref.o[1],raw[0]-ref.o[0]),target=[raw[0]-Math.sin(t)*45,raw[1]+Math.cos(t)*45];
    const ctx=S.begin(curvedFour,raw,300,300),path=S.projectPath(ctx,target);
    assert.ok(ctx.curve&&path.length>4);
    close(ctx.curve.r,ref.r);
    for(const p of path)close(Math.hypot(p[0]-ref.o[0],p[1]-ref.o[1]),ref.r);
    // Both fixed vanishing poles lie on the actual selected circle.
    for(const pole of pair)close(Math.hypot(pole[0]-ref.o[0],pole[1]-ref.o[1]),ref.r);
}
const straightMember=S.begin(curvedFour,[100,150],300,300);
assert.deepEqual(S.project(straightMember,[180,150]),[180,150]);
assert.ok(straightMember.line&&!straightMember.curve);
const fiveCenter=S.begin(curvedFive,[90,110],300,300),centerEnd=S.project(fiveCenter,[135,140]);
assert.ok(fiveCenter.line&&!fiveCenter.curve);
close((centerEnd[0]-150)*40-(centerEnd[1]-150)*60,0);
console.log("SOUL_SNAP_CURVED_FOUR_FIVE_GEOMETRY_PASS");

const vanRef={mode:6,points:[[-.2,.8],[.1,.2],[1.2,.8],[.9,.2]]},vg=S.vanishingGeometry(vanRef.points,300,300);
assert.equal(vg.kind,"finite");close(vg.point[0],150);close(vg.point[1],-180);
const partial=S.guideSegments({mode:6,points:vanRef.points.slice(0,2)},300,300,[0,0,300,300],1);assert.equal(partial.length,1);
assert.equal(S.guideSegments({mode:6,points:vanRef.points.slice(0,3)},300,300,[0,0,300,300],1).length,1);
const fan=S.guideSegments(vanRef,300,300,[0,0,300,300],1);assert.ok(fan.length>20);
for(const [a,b] of fan)close((a[0]-vg.point[0])*(b[1]-vg.point[1])-(a[1]-vg.point[1])*(b[0]-vg.point[0]),0);
const vctx=S.begin(vanRef,[100,180],300,300),vpoint=S.project(vctx,[180,130]);
close((vpoint[0]-vg.point[0])*(180-vg.point[1])-(vpoint[1]-vg.point[1])*(100-vg.point[0]),0);
const parallelRef={mode:6,points:[[.1,.2],[.5,.4],[.15,.7],[.55,.9]]};
const pg=S.vanishingGeometry(parallelRef.points,300,300);assert.equal(pg.kind,"parallel");
const pl=S.begin(parallelRef,[100,150],300,300),end=S.project(pl,[190,290]);close((end[1]-150)*2,end[0]-100);
for(const [a,b] of S.guideSegments(parallelRef,300,300,[0,0,300,300],1))close((b[1]-a[1])*2,b[0]-a[0]);
assert.equal(S.vanishingGeometry([[.1,.2],[.5,.4],[.5,.4],[.1,.2]],300,300).kind,"parallel");
assert.equal(S.vanishingGeometry([[.1,.2],[.1,.2],[.5,.4],[.1,.2]],300,300),null);
assert.equal(S.vanishingGeometry([[.1,.2],[.5,.4],[.15,.7],[.55,.9000000001]],300,300).kind,"parallel");
console.log("SOUL_VANISHING_GRID_EXACT_GEOMETRY_PASS");

const rig3={id:1,x:.5,y:.5,yaw:35,pitch:-25,roll:0,fov:55,distance:8,xy:true,xz:true,yz:true},page=[0,0,300,300];
const cam=S.perspectiveCamera(rig3,300,300),a3=S.cameraPoint(cam,[0,0,0]),b3=S.cameraPoint(cam,[2,0,0]),c3=S.cameraPoint(cam,[4,0,0]);
assert.deepEqual(S.imagePoint(cam,a3),[150,150]);const pa=S.imagePoint(cam,a3),pb=S.imagePoint(cam,b3),pc3=S.imagePoint(cam,c3);assert.ok(Math.hypot(pc3[0]-pb[0],pc3[1]-pb[1])<Math.hypot(pb[0]-pa[0],pb[1]-pa[1]),"perspective depth foreshortening");
const grid=S.perspectiveSegments(rig3,300,300,page);assert.ok(grid.length>35&&grid.length<=78&&grid.flat(2).every(Number.isFinite));assert.notDeepEqual(grid,S.perspectiveSegments({...rig3,yaw:-45,roll:20},300,300,page));assert.notDeepEqual(grid,S.perspectiveSegments({...rig3,fov:90},300,300,page));
assert.equal(S.projectedSegment(cam,[0,0,-100],[1,0,-100],page),null);
const d3=S.perspectiveDirections(rig3,300,300,[100,170]);assert.equal(d3.length,3);
const sc3=S.begin({mode:10,...rig3},[100,170],300,300),axis3=d3[0],q3=S.project(sc3,[100+axis3[0]*50,170+axis3[1]*50+1]);close((q3[0]-100)*axis3[1]-(q3[1]-170)*axis3[0],0);assert.ok(S.perspectiveSegments({...rig3,x:-.1,y:1.1,distance:2},300,300,page).flat(2).every(Number.isFinite));
console.log("SOUL_3D_PERSPECTIVE_GEOMETRY_PASS actual pinhole foreshortening, near clip, pose and axis snap");

// Actual authored point set excludes generated provisional and derived intersections.
assert.deepEqual(S.anchorPoints({mode:5,calibrationPoints:[[.2,.3]],points:[[.2,.3],[.6,.5]]}),[[.2,.3]]);
assert.deepEqual(S.anchorPoints({mode:8,calibrationPoints:[],points:[[.5,.5]]}),[]);
assert.deepEqual(S.anchorPoints({mode:4,x:-.2,y:.5}),[[-.2,.5]]);
assert.deepEqual(S.anchorPoints({mode:2,angle:45,spacing:20}),[]);
assert.deepEqual(S.anchorPoints({mode:6,points:[[0,0],[.2,.2],[1,0],[.8,.2]]}),[[0,0],[.2,.2],[1,0],[.8,.2]]);
