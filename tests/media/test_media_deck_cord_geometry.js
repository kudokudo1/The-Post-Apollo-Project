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

test("closed endpoints use actual dock faces and choose a usable vertical edge", () => {
    const screen = {width:600,height:400};
    const left = {x:50,y:8,width:45,height:36}, right = {x:430,y:8,width:41,height:36};
    const side = context.launcherMouth(left,p(420,18),screen);
    near(side.point,p(87,43)); near(side.outward,p(0,1));
    const bottom = context.launcherMouth(left,p(60,200),screen);
    near(bottom.point,p(60,43)); near(bottom.outward,p(0,1));
    const joined = context.launcherRun(left,right,screen);
    near(joined.a,p(87,43)); near(joined.b,p(438,43));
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
    near(low.a,p(115,352));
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

test("covered launcher math preserves exact-owner and same-screen contact", () => {
    const screen = {width:800,height:640}, other = {width:800,height:640};
    const face = {x:320,y:5,width:100,height:35}, mate=p(550,200);
    const found=context.closedLauncherContact(face,screen,screen,true,mate,true,false);
    near(found.point,p(412,39));
    assert.equal(found.angle,0);
    assert.equal(context.closedLauncherContact(face,other,screen,true,mate,true,false),null);
    assert.equal(context.closedLauncherContact(face,screen,screen,false,mate,true,false),null);
    assert.equal(context.closedLauncherContact(face,screen,screen,true,mate,false,false),null);
    const held=context.closedLauncherContact(face,screen,screen,true,mate,false,true);
    assert.equal(held.angle,found.angle);
    near(held.point,found.point);
    assert.equal(context.returnedToLauncher(held.point,held),true);
    assert.equal(context.returnedToLauncher(p(740,510),held),false);
});

test("one ApolloSong instance owns both grips; providers never paint or implement independent cable gestures", () => {
    const load = n => fs.readFileSync(path.join(__dirname, "../../widgets", n+".qml"),"utf8");
    const core=load("MediaDeckApolloSongCord");
    assert.match(core,/Plug \{ id: a/);
    assert.match(core,/Plug \{ id: b/);
    assert.match(core,/MediaDeckRubberLead/);
    assert.match(core,/coveredEvidence[\s\S]*?lastCoveredEnd.screen === lead.sourceScreen/);
    assert.match(core,/portPolicy\?\.commit/);
    assert.doesNotMatch(core,/\b(?:pickupContact|returnsToLauncher|launcherHandle)\b/);
    // Paint intent is independent of inherited Qt visibility. An active grab
    // survives covering; an idle claimed head needs an exposed fitting.
    assert.match(core,/readonly property bool paintHead: lead\.paintHeads\s*&& \(grip\.active \|\| \(pickedOrPaintable && \(!socketKey \|\| !!fitted\)\)\)/);
    assert.match(core,/visible: paintHead\s*[^]*?enabled: visible/);
    assert.match(core,/return grip\.endpoint\(paintHead,\s*\{point: frame\.junction, axis: frame\.axis\},\s*witnessedHostContact \?\? lead\.portPolicy\?\.retreated\(headId\) \?\? closedCordEnd\)/);
    assert.match(core,/readonly property bool insideOneLauncher: !captured && !!a\.closedLauncherOwner\s*&& a\.closedLauncherOwner === b\.closedLauncherOwner/);
    assert.match(core,/function routeKey\(first, second, tension\) \{\s*return !insideOneLauncher/);
    for(const operation of ["begin","sample","aim","finishOnOutput","settle"])
        assert.ok(core.includes("grip."+operation+"("));
    for(const name of ["MediaDeckSystemMonitorLead","MediaDeckAppEmpressLead",
        "MediaDeckApolloSongLibrary","MediaDeckApolloSongRecorder","MediaDeckUsbCLead"]) {
        assert.match(load(name),/MediaDeckApolloSong(?:Analog|Cord)/);
        assert.doesNotMatch(load(name),/MediaDeckRubberLead|onPullArmed|onPullMoved|onPullEnded/);
    }
    const deck=load("MediaDeckW");
    assert.match(deck,/delegate: MediaDeckApolloSongAnalog/);
    assert.match(deck,/MediaDeckApolloSongLibrary/);
    assert.match(deck,/MediaDeckApolloSongRecorder/);
    assert.doesNotMatch(deck,/persistentCordFrames|recorderPatchLead|hifiDanglingLead|receiverProgramCables/);
});

test("audio providers require exact source and destination evidence; the shared renderer cannot grant a lease", () => {
    const load = n => fs.readFileSync(path.join(__dirname, "../../widgets", n+".qml"),"utf8");
    const app=load("MediaDeckAppEmpressLead"), library=load("MediaDeckApolloSongLibrary");
    const recorder=load("MediaDeckApolloSongRecorder");
    assert.match(app,/if \(!fullPatch \|\| !seatedForAudio \|\| !liveStream \|\| audioWorker.running\) return false/);
    assert.match(app,/socket === own && !launcherPickup && lead.seatedForAudio/);
    assert.match(library,/matchesSeat\?\.\(expected\)/);
    assert.match(library,/detachClosedSeat\(expected\)/);
    assert.match(recorder,/sourceAttached && epoch && endpointB.socketKey === epoch.socket/);
    assert.match(recorder,/reservations\?\.\[secondId\] !== destination/);
    assert.match(recorder,/owner.detachClosedReceiverSeat\(proof\)/);
});

test("shared held-contact steering respects typed home and exact collision rules", () => {
    const load = n => fs.readFileSync(path.join(__dirname, "../../widgets", n+".qml"),"utf8");
    assert.match(load("MediaDeckCordGrip"), /registry\?\.stepGrab\?\.\(motion, delta,/);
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

test("a cold stock endpoint can paint only at its real same-output launcher's edge", () => {
    const screen = {width: 1000, height: 750};
    const face = {x: 792, y: 0, width: 68, height: 30};
    const peerFace = {x: 220, y: 0, width: 70, height: 30};
    const cold = context.ownedLauncherPaint(face, screen, screen, null, peerFace);
    near(cold.point, p(800, 29));
    near(cold.axis, p(0, 1));
    const openPeer = context.ownedLauncherPaint(face, screen, screen, p(855, 320), peerFace);
    near(openPeer.point, p(852, 29));
    assert.equal(context.ownedLauncherPaint(face, {...screen}, screen, null, peerFace), null);
    assert.equal(context.ownedLauncherPaint(null, screen, screen, null, peerFace), null);
    const bottom = {x: 792, y: 720, width: 68, height: 30};
    near(context.ownedLauncherPaint(bottom, screen, screen, p(811, 300), null).axis, p(0, -1));
});

test("mounted collar coordinates observe every moving ancestor before mapping", () => {
    const root = {};
    const touched = new Set();
    const moving = (name, parent) => {
        const item = {parent};
        for (const property of ["x","y","width","height","rotation","scale","transformOrigin"])
            Object.defineProperty(item, property, {get() { touched.add(name + "." + property); return 1; }});
        return item;
    };
    const mount = moving("mount", root);
    const collar = moving("collar", mount);
    collar.mapToItem = (target, x, y) => {
        assert.equal(target, root);
        for (const name of ["mount","collar"])
            for (const property of ["x","y","width","height","rotation","scale","transformOrigin"])
                assert.ok(touched.has(name + "." + property));
        return p(x + 90,y + 27);
    };
    near(context.mountedPoint(collar,root,15,6.4),p(105,33.4));
    assert.equal(context.mountedPoint(collar,{},15,6.4),null);
});

test("analog and USB-C expose metal in the preview and seat only on an accepted fit", () => {
    const load = name => fs.readFileSync(path.join(__dirname, "../../widgets", name), "utf8");
    const cord = load("MediaDeckApolloSongCord.qml");
    const analog = load("MediaDeckApolloSongAnalog.qml");
    const usb = load("MediaDeckUsbCLead.qml");
    assert.match(cord, /seated: !pulled && !!fitted/);
    assert.match(cord, /committedOverlap = !pulled && fitted/);
    assert.match(cord, /socketKey = lead\.portPolicy\?\.commit/);
    assert.match(analog, /insertionLip: row\.jointPoint/);
    assert.match(analog, /tipVisible: !sleeve\.parent\.pinSeated/);
    assert.match(usb, /insertionLip: row\.seat/);
    assert.match(usb, /contacting: parent\.pinSeated/);
});

test("covered hosts supply a real same-output case edge without inferring a socket", () => {
    const owner = {}, screen = {width:1000,height:700};
    const face = {x:20,y:30,width:240,height:180};
    const right = context.coveredHostContact({owner,screen,face,edge:"right",corner:12},screen,p(500,100));
    near(right.point,p(258,100));
    near(right.axis,p(1,0));
    const other = context.coveredHostContact({owner,screen,face,edge:"bottom",corner:12},screen,p(110,165));
    near(other.point,p(110,208));
    near(other.axis,p(0,1));
    assert.equal(context.coveredHostContact({owner,screen:{...screen},face},screen,p(0,0)),null);
    assert.equal(context.coveredHostContact({owner,screen,face},screen,null),null);
    assert.equal(context.coveredHostContact({owner,screen,face:{x:900,y:0,width:100,height:200},edge:"right"},screen,p(100,100)),null);
});

test("rounds downward socket bends at short and reversed pulls without changing the hardware or cord budget", () => {
    const a=p(550,430), outward=p(0,1), screen={width:1400,height:1000};
    function shape(dx,dy,slack,other) {
        const b=p(a.x+dx,a.y+dy), length=Math.hypot(dx,dy)+slack;
        const routed=context.drape(solve(a,outward,b,other),length,screen.width,screen.height,1);
        const previous=context.softenMiddleJoin(context.spreadElbow(routed,length,screen.width,screen.height),length);
        const next=context.roundMiddleCrest(previous,screen.width,screen.height);
        const oldPeak=context.middleCurvaturePeak(previous,.55,60);
        const newPeak=context.middleCurvaturePeak(next,.55,60);
        assert.ok(newPeak <= oldPeak*1.018+1e-5);
        near(next.a,previous.a); near(next.b,previous.b);
        near(next.c0,previous.c0); near(next.c3,previous.c3);
        near(minus(next.mid,next.c1),minus(next.c2,next.mid));
        assert.ok(Math.abs(context.routeLength(next)-context.routeLength(previous))<.072);
        return newPeak/Math.max(1e-6,oldPeak);
    }
    assert.ok(shape(22,-30,35,p(1,0)) < .25, "short reversed elbow must actually round");
    assert.ok(shape(110,-95,115,p(1,0)) < .25, "long reversed pull must actually round");
    assert.ok(shape(40,5,35,p(1,0)) < .25, "short sideways pull must actually round");
    for (const x of [10,22,40,70,110,180])
        for (const y of [-95,-30,5,38,90,180])
            for (const slack of [14,35,70,115])
                for (const v of [p(0,1),p(0,-1),p(-1,0),p(1,0)]) shape(x,y,slack,v);
    const straight=solve(p(550,430),p(0,1),p(550,565),p(0,-1));
    assert.equal(context.roundMiddleCrest(straight,screen.width,screen.height), straight);
});

test("a coaxially reversed cardinal neck turns beside its own plug", () => {
    for (const [x,y] of [[1,0],[-1,0],[0,1],[0,-1]]) {
        const neck = p(x,y), ortho = p(-y,x);
        for (const reach of [12,48,115,350]) {
            const a=p(520,360), b=p(a.x-reach*x,a.y-reach*y);
            const route=solve(a,neck,b,neck,0);
            const center=p((a.x+b.x)/2,(a.y+b.y)/2);
            const bow=minus(route.mid,center);
            assert.ok(Math.abs(bow.x*ortho.x+bow.y*ortho.y)>1,
                "reserve a lateral shoulder, not a collinear retrace");
            near(normalize(minus(route.c0,a)),neck);
            near(normalize(minus(route.c3,b)),neck);
            near(minus(route.mid,route.c1),minus(route.c2,route.mid));
            const reversed=solve(b,neck,a,neck,0);
            segments(route).forEach((point,i)=>near(point,segments(reversed)[6-i]));
            const almost=solve(a,neck,p(b.x+ortho.x*.05,b.y+ortho.y*.05),neck,0);
            near(route.mid,almost.mid,.1);
        }
    }
});

test("one fixed lead takes up visual slack during a backward side or bottom pull", () => {
    const a=p(720,860), available=400;
    for (const fixed of [p(0,1),p(1,0)]) {
        let prior=null, side=1;
        for (let y=700;y<=970;y++) {
            const b=p(740,y), free=p(0,-1);
            const painted=context.returnLayLength(a,b,available);
            let route=context.drape(solve(a,fixed,b,free,context.cordTension(a,b,0)),painted,1366,980,side);
            route=context.roundMiddleCrest(context.softenMiddleJoin(
                context.spreadElbow(route,painted,1366,980),painted),1366,980);
            near(route.a,a); near(route.b,b);
            near(normalize(minus(route.c0,a)),fixed);
            near(normalize(minus(route.c3,b)),free);
            if (prior) near(route.mid,prior.mid,2);
            side=route.slackSide||side;
            prior=route;
        }
    }
    assert.ok(context.returnLayLength(a,p(740,841),available)<35);
    assert.equal(context.returnLayLength(a,p(1120,860),available),available);
    const source=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckApolloSongCord.qml"),"utf8");
    assert.match(source,/fixedA !== fixedB, known\(first\) && known\(second\)/);
    assert.match(source,/Cord.visibleLeadLength\(first\?\.point, second\?\.point, shownLeadLength/);
    assert.equal(context.visibleLeadLength(a,p(740,841),available,true,true,1),context.returnLayLength(a,p(740,841),available));
    assert.doesNotMatch(source,/lead\.retainedLeadLength = dragLeadLength/);
    assert.doesNotMatch(source,/captured\?\.dragLeadLength/);
});

test("free mates follow early, hold their pose without new movement, and reverse exactly", () => {
    for (const scale of [.24,.4,.6,.8,1,1.2]) {
        const anchor=p(300,300), held=p(240,300), budget=180*scale+75;
        const start=context.followLooseEnd(anchor,held,held,budget,scale);
        near(start,anchor);
        for (const delta of [2,8,20,50,100]) {
            const target=p(held.x-delta,held.y+delta*.15);
            const pose=context.followLooseEnd(anchor,held,target,budget,scale);
            assert.ok(norm(minus(pose,anchor))>0);
            near(pose,context.followLooseEnd(anchor,held,target,budget,scale));
            assert.ok(norm(minus(pose,target))<=budget+1e-8);
        }
        near(context.followLooseEnd(anchor,held,held,budget,scale),anchor);
    }
    const load=n=>fs.readFileSync(path.join(__dirname,"../../widgets",n+".qml"),"utf8");
    const core=load("MediaDeckApolloSongCord"),grip=load("MediaDeckCordGrip"),rigid=load("MediaDeckWidgetPatchBay");
    assert.match(core,/Cord\.followLooseEnd\(towStart\.junction,pullStartJunction/);
    assert.match(core,/junction:\{x:joint\.x,y:joint\.y\}/);
    assert.doesNotMatch(core,/junction:tail/);
    assert.match(core,/if \(lead.captured\) return headFrame/);
    assert.match(core,/grip.finishOnOutput/);
    assert.match(rigid,/lifecycle.finishOnOutput/);
    assert.match(grip,/candidate:inside \? pose.candidate : null/);
});
