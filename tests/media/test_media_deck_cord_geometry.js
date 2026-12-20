const fs = require("node:fs");
const test = require("node:test");
const assert = require("node:assert/strict");
const vm = require("node:vm");
const path = require("node:path");
const context = {};
vm.runInNewContext(fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckCordGeometry.js"), "utf8")
    .replace(/^\.pragma library\n/, ""), context);

const { solve, bounds, svg } = context;
const p = (x, y) => ({ x, y });
const minus = (a, b) => p(a.x-b.x, a.y-b.y);
const norm = d => Math.hypot(d.x, d.y);
const normalize = d => p(d.x/norm(d),d.y/norm(d));
const near = (a,b,epsilon=1e-8) => assert.ok(norm(minus(a,b)) < epsilon, JSON.stringify([a,b]));
const segments = g => [g.a,g.c0,g.c1,g.mid,g.c2,g.c3,g.b];

test("exact rotated exits and a continuous center tangent at short and long distances", () => {
    for (const distance of [0.1, 2, 15, 100, 1200]) {
        for (let sector = 0; sector < 32; ++sector) {
            const rad = sector * Math.PI / 16;
            const a = p(-10,110), b = p(distance * .65 - 10, 110 + distance * .9);
            const u = p(Math.cos(rad),Math.sin(rad));
            const v = p(Math.cos(1.4+rad),Math.sin(1.4+rad));
            const g = solve(a,u,b,v);
            near(g.a,a); near(g.b,b);
            near(normalize(minus(g.c0,a)),u);
            near(normalize(minus(g.c3,b)),v);
            near(minus(g.mid,g.c1),minus(g.c2,g.mid));
            assert.ok(norm(minus(g.c0,a)) <= 57.0001);
            assert.ok(norm(minus(g.c3,b)) <= 57.0001);
            const clip = bounds(g,8);
            for (const mark of segments(g)) {
                assert.ok(mark.x - clip.x >= 7.99 && clip.x + clip.width - mark.x >= 7.99);
                assert.ok(mark.y - clip.y >= 7.99 && clip.y + clip.height - mark.y >= 7.99);
            }
        }
    }
});

test("solves the same screen route across layers, in reverse, or when translated", () => {
    const a = p(20,80), b = p(690,170), u = p(0,-1), v = p(1,.3);
    const origin = p(500.25,-10.5);
    const translate = q => p(q.x+origin.x,q.y+origin.y);
    const first = solve(a,u,b,v);
    const reverse = solve(b,v,a,u);
    const moved = solve(translate(a),u,translate(b),v);
    segments(first).forEach((q,i) => {
        near(q,segments(reverse)[6-i]);
        near(q,minus(segments(moved)[i],origin));
    });
    assert.match(svg(moved,origin.x,origin.y),/^M 20 80 C .* C .* 690 170$/);
});

test("small frame-to-frame contact motion has bounded geometry, without a minimum slack snap", () => {
    for (const distance of [1, 5, 14, 25, 165, 1045]) {
        const a=p(30,30), b=p(30+distance,30);
        const first=solve(a,p(0,-1),b,p(0,-1));
        const moved=solve(a,p(.002,-1),p(b.x+.16,b.y+.24),p(-.002,-1));
        segments(first).forEach((q,i) => near(q,segments(moved)[i],.65));
    }
    const straight=solve(p(30,30),p(0,1),p(30,88),p(0,-1));
    assert.ok(segments(straight).every(q=>q.x===30));
    assert.equal(solve(p(8,8),p(0,1),p(8,8),p(0,-1)),null);
    assert.equal(svg(null),"");
});

test("carries both real neck tangents through a continuous, padded under-case waypoint", () => {
    for (const [a,b] of [[p(280,30),p(340,95)], [p(40,60),p(340,75)], [p(20,80),p(20,220)]]) {
        const outer = {x:80,y:40,width:160,height:200};
        const u = p(0,-1), v = p(-1,0);
        const runs = context.underCase(a,u,b,v,outer);
        assert.equal(runs.length,2);
        near(runs[0].a,a); near(runs[1].b,b);
        near(runs[0].b,runs[1].a);
        near(normalize(minus(runs[0].c0,a)),u);
        near(normalize(minus(runs[1].c3,b)),v);
        near(normalize(minus(runs[0].b,runs[0].c3)),normalize(minus(runs[1].c0,runs[1].a)));
        assert.ok(runs[0].b.x >= 98 && runs[0].b.x <= 222);
        assert.ok(runs[0].b.y >= 58 && runs[0].b.y <= 222);
        assert.equal((svg(runs).match(/ C /g) || []).length,4);
        assert.equal((svg(runs).match(/M /g) || []).length,1);
        const clip = bounds(runs,10);
        for (const q of runs.flatMap(segments))
            assert.ok(q.x >= clip.x+10 && q.x <= clip.x+clip.width-10
                && q.y >= clip.y+10 && q.y <= clip.y+clip.height-10);
    }
});

test("closed endpoints use real dock lips and leave through the underside when both are closed", () => {
    const screen = {width:600,height:400};
    const left = {x:50,y:8,width:45,height:36}, right = {x:430,y:8,width:41,height:36};
    const side = context.launcherMouth(left,p(420,18),screen);
    near(side.point,p(94,18)); near(side.outward,p(1,0));
    const bottom = context.launcherMouth(left,p(60,200),screen);
    near(bottom.point,p(60,43)); near(bottom.outward,p(0,1));
    const joined = context.launcherRun(left,right,screen);
    near(joined.a,p(88,43)); near(joined.b,p(437,43));
    near(normalize(minus(joined.c0,joined.a)),p(0,1));
    near(normalize(minus(joined.c3,joined.b)),p(0,1));
    assert.equal(context.launcherRun(left,{x:590,y:8,width:4,height:36},screen),null);
    assert.equal(context.launcherRun(left,left,screen),null);
});

test("a loose launcher tail stays short and uses the side when the bottom is clipped", () => {
    const screen = {width:600,height:400};
    const normal = context.launcherTail({x:90,y:8,width:50,height:42},screen);
    near(normal.a,p(115,49));
    assert.ok(norm(minus(normal.b,normal.a)) < 30);
    const low = context.launcherTail({x:90,y:351,width:50,height:48},screen);
    near(low.a,p(139,375));
    assert.ok(low.b.x > low.a.x && low.b.y < low.a.y && low.b.y < screen.height);
    assert.equal(context.launcherTail({x:90,y:8,width:0,height:0},screen),null);
});

test("a missing visual mate makes a bounded point, never a guessed socket", () => {
    const unknown = context.unknownEnd(p(400, 350), 800, 600);
    near(unknown.point, p(414,374));
    near(unknown.axis, p(0,-1));
    near(context.unknownEnd(p(790,594),800,600).point,p(776,570));
    assert.equal(context.unknownEnd(p(-1,0),800,600), null);
    assert.equal(context.unknownEnd(p(10,10),undefined,600), null);
    near(context.unknownEnd(p(400,350),800,600,-200,-100).point,p(414,374));
});

test("first Weather grab retains visual refuge without reopening its provider", () => {
    const source = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckSystemMonitorLead.qml"), "utf8");
    const expr = source.split("readonly property var hiddenHeldEnd: ")[1]
        .split("\n    readonly property var tuckedEdge:")[0];
    const route = new Function("weatherLink","sourceVisible","sourcePlugInHand","sourcePlugLoose","directRoute","hasFit","fitRetreat",
        "homeAvailable","pointOnSource","targetRetreat","CordGeometry","sourcePoint","sourceScreen","Qt","mixerGrip","mixerPlugPulled","return "+expr);
    const src=p(500,100), dock=p(420,58), fit={point:p(200,210),axis:p(1,0)};
    const testRoute=(held,fitRoute,available,validHome,parked=false)=>route(true,true,held,parked,false,!!fitRoute,fitRoute,available,
        ()=>validHome,dock,context,src,{width:1366,height:980},{point:p},{parked:false,launcherParked:false},false);
    assert.equal(testRoute(false,null,true,true),null);
    near(testRoute(true,null,true,true).point,dock);
    near(testRoute(false,null,true,true,true).point,dock);
    assert.equal(testRoute(true,fit,true,true),fit);
    near(testRoute(true,null,false,true).point,p(514,124)); // occupied home is not an alternate target
});

test("tucked PX-6 preserves real targets without creating a new handle", () => {
    const overlay = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckSystemMonitorLead.qml"), "utf8");
    const deck = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckW.qml"), "utf8");
    const edgeExpr = overlay.split("readonly property var tuckedEdge: ")[1]
        .split("\n    readonly property point destinationPoint:")[0];
    const edge = new Function("tuckedSource","directRoute","hasFit","homeAvailable","fallbackPoint","sourceScreen","sourcePoint","Qt","return "+edgeExpr);
    const run = (tucked, direct, fit, available, fallback) =>
        edge(tucked,direct,fit,available,p(fallback,20),{width:1200},p(800,220),{point:p});
    near(run(true,false,false,true,-1).point,p(1199,220));
    assert.equal(run(true,false,false,true,900),null);
    assert.equal(run(true,false,true,true,-1),null);
    assert.equal(run(true,false,false,false,-1),null);
    assert.equal(run(false,false,false,true,-1),null);
    const tuckedSeat = overlay.split("readonly property bool tuckedRemoteSeat: ")[1]
        .split("\n    readonly property bool directRoute:")[0];
    const realMate = new Function("tuckedSource","mixerPlugPulled","mixerGrip","pointOnSource","return "+tuckedSeat);
    const mate = (lamp, parked, pulled) => realMate(true,pulled,{launcherParked:lamp,parked,
        launcherSeat:p(100,100),beltSeat:p(130,130)},q=>q.x>=0);
    assert.ok(mate(true,false,false) && mate(false,true,false) && mate(false,false,true));
    assert.equal(mate(false,false,false),false);
    assert.match(overlay,/sourceVisible \|\| tuckedSource/);
    assert.match(overlay,/!canReach && !tuckedSource/);
    assert.match(deck,/if \(patchSockets\.hasFit\(name\)\) return patchSockets\.retreatFor\(name\)/);
    assert.match(deck,/!mixerExposed && recorderExposed[\s\S]*?mixerSeamPoint/);
    assert.match(deck,/!mixerExposed && receiverExposed[\s\S]*?mixerSeamPoint/);
});

test("Deck Out's first grab and App Control's visual layer are independent of route authorization", () => {
    const deck = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckW.qml"), "utf8");
    const empress = fs.readFileSync(path.join(__dirname, "../../widgets/MediaDeckAppEmpressLead.qml"), "utf8");
    assert.match(deck,/heldByOwner: plugDragLayer\.owner\?\.housing === hifiFreePlug/);
    assert.match(deck,/fullScreenDraggedCord\.localLead === hifiDanglingLead && !!fullScreenDraggedCord\.run/);
    assert.match(deck,/!deck\.hifiTailFits && !heldByOwner && !desktopPaint/);
    assert.match(empress,/visualHandOrPark: appGrip\.pressed \|\| receiverGrip\.pressed/);
    assert.match(empress,/cordGrip\.parkedOn\(plugId, lead\.sourceScreen\)/);
    assert.match(empress,/if \(!fullPatch \|\| !seatedForAudio \|\| !liveStream \|\| audioWorker\.running\) return false/);
    assert.match(empress,/if \(!launcherAtPickup && !parked && lead\.fullPatch\) lead\.tryAudioReseat\(\)/);
});

test("stock/spawned, Weather, Deck Out and EMP use one held-contact solver", () => {
    const names = ["MediaDeckWidgetPatchBay", "MediaDeckSystemMonitorLead", "MediaDeckW",
        "MediaDeckAppEmpressLead", "MediaDeckUsbCLead"];
    const load = n => fs.readFileSync(path.join(__dirname, "../../widgets", n+".qml"),"utf8");
    assert.match(load("MediaDeckCordGrip"), /registry\?\.stepGrab\?\.\(motion, delta,/);
    for (const item of names) {
        const host = load(item);
        assert.match(host, /MediaDeckCordGrip/);
        for (const step of ["begin", "sample", "aim", "finish"])
            assert.ok(host.includes("." + step + "("), item + " delegates " + step);
        assert.doesNotMatch(host, /\.stepGrab\(motion, delta,/);
    }
    const audio = load("MediaDeckAppEmpressLead");
    assert.match(audio, /tryAudioReseat/);
    const usb = load("MediaDeckUsbCLead");
    assert.match(usb, /commit\(candidate\?\.id \?\? "", "usb-c", headId\)/);
    for (const item of names.slice(0,3)) assert.match(load(item),/\.grabCandidate\(/);
    assert.match(load("MediaDeckAppEmpressLead"),/depth: neckDepth, home: homeGuide, kind: "cable"/);
    const registry = load("MediaDeckVisualPatchRegistry");
    const step = registry.split("function stepGrab")[1].split("    function guidedAngle")[0];
    const home={id:"exact-home"};
    let observations=[];
    const functions={followMotion:()=>({angle:90}), tipForNeck:(_p,a,d)=>p(a,d),
        approach:()=>{observations.push("foreign guide");return {id:"foreign"};},
        guidedAngle:(_a,g)=>g?.id==="exact-home"?0:70,
        nearest:()=>{observations.push("nearest");return {id:"foreign"};}};
    const result=new Function(...Object.keys(functions),"function stepGrab"+step+";return {stepGrab,grabCandidate};")
        (...Object.values(functions));
    const exact=result.stepGrab({},p(6,8),p(70,30),{depth:38,guidedHome:home});
    assert.equal(exact.angle,0);
    near(exact.contact,p(0,38));
    assert.deepEqual(observations,[]);
    const common=result.stepGrab({},p(6,8),p(70,30),{depth:38,canFit:true});
    assert.equal(common.guide.id,"foreign");
    near(common.contact,p(70,38));
    near(result.stepGrab({},p(6,8),p(70,30),{depth:38,rigidTip:p(10,50)}).contact,p(10,50));
    assert.equal(result.grabCandidate("plug",common.contact,13,"cable",false),null);
    assert.equal(result.grabCandidate("plug",common.contact,13,"cable",true).id,"foreign");
    assert.deepEqual(observations,["foreign guide","nearest"]);
});
