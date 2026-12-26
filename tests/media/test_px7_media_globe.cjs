const assert=require("node:assert/strict");
const fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const widgets=path.resolve(__dirname,"../../widgets");
const code=fs.readFileSync(path.join(widgets,"MediaDeckPx7OrbGeometry.js"),"utf8");
const orb=vm.runInNewContext(code.replace(/^\.pragma library/,"")
    +"\n({identity,reverseHome,rollMedia,mediaPlane,interpolate,point,viewFrame,viewVertex,viewPoint,shelfCamera,shelfLocalPoint,containsGlobePoint,skin,skinFinish,glassInkPoint,fitGlassInk,faceHome,microphonePose,outputPose,nearestFace,viewTwistDelta,advanceCapTwist,nearestFaceDetent,multiply,axis});");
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
assert.match(shell,/Orb\.skinFinish\(p,light\)/);
assert.match(shell,/createRadialGradient[\s\S]*?arc\(0,0,extent[\s\S]*?c.fillStyle=tint/);
for(const lon of [0,1,2,Math.PI,Math.PI*2]) {
    const a=orb.skinFinish(orb.skin(-.00001,lon),.4);
    const b=orb.skinFinish(orb.skin(.00001,lon),.4);
    assert.ok(a.every((x,i)=>Math.abs(x-b[i])<.0001),"no material seam at equator");
}
for(const lat of [-Math.PI/2,-.7,0,.7,Math.PI/2]) {
    const a=orb.skinFinish(orb.skin(lat,0),.6);
    const b=orb.skinFinish(orb.skin(lat,Math.PI*2),.6);
    assert.ok(a.every((x,i)=>Math.abs(x-b[i])<1e-9),"wrap closes at the meridian");
}
for(const [x,y] of [[1,0],[0,1],[.6,.8]]) {
    for(const pose of [0,Math.PI/2,Math.PI]) {
        const q=orb.rollMedia(orb.identity(),x*pose*r/1.75,y*pose*r/1.75,r);
        const cam=orb.viewFrame(q,r), ink=[];
        for(let j=0;j<24;j++) for(let i=0;i<32;i++) {
            const p=orb.skin(((j+.5)/24-.5)*Math.PI,(i+.5)/32*Math.PI*2);
            if(orb.viewVertex(cam,p.x,p.y,p.z).z<=.18) continue;
            ink.push(orb.skinFinish(p,.45)); // isolate texture from moving specular
        }
        assert.ok(ink.length>180);
        assert.ok(Math.min(...ink.map(a=>a[3]))>.14,"no unpainted flank");
        assert.ok(Math.max(...ink.map(a=>a[3]))-Math.min(...ink.map(a=>a[3]))>.1);
        assert.ok(Math.max(...ink.map(a=>a[0]))-Math.min(...ink.map(a=>a[0]))>.05);
        assert.ok(ink.every(a=>a[2]>a[1] && a[1]>a[0]),"every visible facet stays blue");
        assert.ok(Math.max(...ink.map(a=>a[3]))<.57,"media remain visible through the glass");
    }
}
const deck=fs.readFileSync(path.join(widgets,"MediaDeckW.qml"),"utf8");
assert.match(deck,/!deck\.px7TapeRackView\s*&& !reelTakeScreen\.item\.orbPreviewEnabled/);
assert.match(deck,/objectName: "mediaDeckPx7TapeCarrierCap"[\s\S]*?visible: !takeMenu\.orbPreviewEnabled/);
assert.match(deck,/rackItemHit\(tapeTrackList,point\)/);
assert.match(deck,/rackItemHit\(prepareLibraryCassette,point\)/);
assert.match(deck,/rackItemHit\(tapeSpineRow,point\)[\s\S]*?tapeSpineRow.children\).some/);
assert.match(deck,/blocking: !takeMenu.orbPreviewEnabled[\s\S]*?!domeTrackball.rackControls\(at\)[\s\S]*?event.accepted=false/);
assert.match(body,/TextHashGlow[\s\S]*?safeSource: ink/);
assert.match(body,/Orb\.glassInkPoint\(ribbon.camera,r,ribbon.sign,u,v\)/);
assert.match(body,/id: glyph[\s\S]*?Matrix4x4[\s\S]*?TextHashGlow[\s\S]*?safeSource: ink/);
assert.match(deck,/discTitle: takeCaptionInk.text[\s\S]*?tapeTitle: tapeRackTitle.caption/);
for(const sign of [1,-1]) {
    const cam=orb.viewFrame(sign===1?orb.identity():orb.reverseHome(),r);
    const p=orb.glassInkPoint(cam,r,sign,20,-62);
    const q=orb.glassInkPoint(cam,r,sign,21,-62);
    assert.ok(p && q && p.y<0 && q.x>p.x,"each settled label reads left-to-right");
    assert.equal(orb.glassInkPoint(cam,r,-sign,20,-62),null);
}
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

assert.match(body,/Orb\.fitGlassInk[\s\S]*?VisualLanguage\.textHashRadius\+2/);
assert.equal(orb.fitGlassInk(80,{x:0,y:0},{x:.6,y:0},{x:0,y:.6},5,9,12),1);
assert.equal(orb.fitGlassInk(80,{x:75,y:0},{x:75.6,y:0},{x:75,y:.6},5,9,12),0);
assert.equal(orb.fitGlassInk(80,{x:52,y:52},{x:52.6,y:52},{x:52,y:52.6},5,9,12),0);

for (const face of ["disc","tape","mic"]) {
    const q=orb.faceHome(face);
    assert.equal(orb.nearestFace(q,"disc",true),face);
    const mouth=orb.mediaPlane(orb.microphonePose(q),1,r);
    assert.ok(Math.abs(mouth.alpha-(face==="mic" ? 1 : 0))<1e-8);
}
const opposing=orb.rollMedia(orb.identity(),Math.PI*r/3.5,0,r);
assert.equal(orb.nearestFace(opposing,"disc",true),"disc","opposite flank stays clear");
const cap=fs.readFileSync(path.join(widgets,"MediaDeckPx7Cap.qml"),"utf8");
assert.match(cap, /ringMesh\(faces,1,circle\(r\*\.217[\s\S]*?,0,neutral\)/);
assert.match(body,/MediaDeckPx7Cap\s*\{[\s\S]*?capFaceDepth:globe.capFaceDepth[\s\S]*?fixedCapPhase:globe.fixedCapPhase/);
assert.match(deck,/MediaDeckPx7Cap\s*\{[\s\S]*?visible: takeMenu.orbPreviewEnabled && !takeMenu.orbShowing[\s\S]*?capFaceDepth: recorderMediaGlobe.item\?\.capFaceDepth[\s\S]*?fixedCapPhase: recorderMediaGlobe.item\?\.fixedCapPhase/);
assert.doesNotMatch(cap,/MouseArea|TapHandler/);
assert.match(body,/enabled: globe.microphoneMounted/);
assert.match(deck,/requestRecorderOrbInput\(true\)/);
assert.match(deck,/controlAt\(at\)/);
assert.match(deck,/recorderTab.pick\(index\);\s*inputChoices.parent.finish\(\);/);
assert.match(deck,/controlsHost: deck.recorderOrbFeature && micFace\?\.enabled/);

for (const pose of ["disc","mic","tape"]) {
    const q=orb.faceHome(pose);
    assert.ok(Math.abs(orb.viewTwistDelta(q,q.map(n=>-n)))<1e-9);
    const altered=orb.rollMedia(q,.5,.8,r);
    assert.ok(Math.abs(orb.viewTwistDelta(q,altered))<1e-9,"pitch and yaw do not tip the fixed cap");
}
const a=orb.identity(), b=[Math.cos(.25),0,0,Math.sin(.25)];
assert.ok(Math.abs(orb.viewTwistDelta(a,b)-.5)<1e-9);
assert.match(body,/fixedCapPhase[\s\S]*?Orb.advanceCapTwist/);

assert.ok(Math.abs(orb.advanceCapTwist(a,b,0)-.5)<1e-9);
const half=orb.faceHome("tape");
assert.ok(Math.abs(orb.advanceCapTwist(half,half.map(n=>-n),.71)-.71)<1e-9);

for(const face of ["disc","tape","mic","output"]) {
    const q=orb.faceHome(face);
    assert.equal(orb.nearestFace(q,"disc",true,true),face);
    assert.ok(Math.abs(orb.mediaPlane(orb.outputPose(q),1,r).alpha-(face==="output"?1:0))<1e-8);
}
assert.match(body,/enabled: globe.outputMounted/);
const route=deck.slice(deck.indexOf("    function chooseRecorderOutput("),deck.indexOf("    property int recorderInputPosition"));
const open=deck.slice(deck.indexOf("    function toggleRecorderOutputPicker("),deck.indexOf("    function chooseRecorderOutput("));
assert.doesNotMatch(open,/recorderOutputDeviceId|receiverReplayPatch\.(?:unplug|useNormalOutput)/);
const operations=[];
const receiverReplayPatch={slot:-1,unplugChoice:"disconnect",unplug(){operations.push("unplug");return true;},useNormalOutput(){operations.push("route");return true;}};
const ctx={rightSidePanel:{item:{transport:{canSelectPlaybackOutput:id=>id==="choice"}}},
    px7TopMenu:{activeOutputMenu:{enabled:false},orbOutputMode:true,orbMediaFace:"tape",targetOrbFace:face=>operations.push(face)},
    recorderOutputPickerOpen:false,recorderOutputDeviceId:"old",receiverReplayPatch,
    recorderApolloCord:{endpointB:{socketKey:""},releaseKnownSeat(){operations.push("release");}},
    patchSockets:{reservations:{}}};
const choose=vm.runInNewContext(route+"\nchooseRecorderOutput",ctx);
assert.equal(choose("choice"),false);
assert.equal(ctx.recorderOutputDeviceId,"old");
assert.deepEqual(operations,[]);
ctx.px7TopMenu.activeOutputMenu.enabled=true;
assert.equal(choose("missing"),false);
assert.deepEqual(operations,[]);
assert.equal(choose("choice"),true);
assert.equal(ctx.recorderOutputDeviceId,"choice");
assert.deepEqual(operations,["route","tape"]);

for(const face of ["disc","tape","mic","output"]) {
    const home=orb.faceHome(face);
    for (const roll of [0,Math.PI/2,Math.PI,3*Math.PI/2]) {
        const orientation=orb.multiply(orb.axis(0,0,1,roll),home);
        const slightlyMoved=orb.rollMedia(orientation,.4,-.7,r);
        const chosen=orb.nearestFaceDetent(slightlyMoved,face);
        assert.ok(Math.abs(chosen.reduce((sum,k,i)=>sum+k*orientation[i],0))>.99999);
        assert.equal(orb.nearestFace(chosen,"disc",true,true),face);
    }
}
assert.match(deck,/readonly property bool orbShowing: orbPreviewEnabled && !lidRaised && glassSettled/);
assert.match(deck,/orbGrabStart=orbGrab \? takeMenu.orbRotation : null/);
assert.match(deck,/cassetteDropTarget \?\? null/);
assert.match(body,/settledFace===faceName/);
console.log("PX-7 closed glass stays mounted, exact roll detents preserve upside down and upright controls");

// The hit-test reverses the actual rendered perspective, including the
// cartridge offset/scale and the top layer depth, rather than using the
// older flat dome projection or the diameter of a lower disc.
for(const q of [orb.identity(),orb.axis(1,0,0,.38),orb.axis(0,1,0,-.45),orb.axis(.7,.2,1,.65)]) {
    for(const depth of [.18,.23,.265]) {
        const pose=orb.shelfCamera(q,1,100,depth);
        for(const [x,y] of [[0,0],[1,24],[15,36],[-20,-20],[49,0],[-49,0]]) {
            const projected=orb.viewPoint(q,x,y,100*depth,100);
            const at=orb.shelfLocalPoint(pose,projected.x,projected.y);
            assert.ok(at && Math.abs(at.x-x)<1e-7 && Math.abs(at.y-y)<1e-7);
        }
    }
}
assert.equal(orb.shelfLocalPoint(orb.shelfCamera(orb.reverseHome(),1,100,.265),0,0),null);
assert.match(body,/function topMediaHit\(point\)[\s\S]*?shelfLocalPoint\(front,sx,sy\)[\s\S]*?cartridge.offset\*cartridgeScale[\s\S]*?layer.item!==disc[\s\S]*?layer.top/);
assert.match(deck,/function frontMediaHit\(point\)[\s\S]*?recorderMediaGlobe.item\?\.topMediaHit\(point\)/);
assert.match(deck,/function discHit\(point\) \{ return !!takeMenu.frontMediaHit\(point\); \}/);
console.log("PX-7 projected media: inverse round and cartridge hit plane agrees with the visible face");

const capPainter=fs.readFileSync(path.join(widgets,"MediaDeckPx7Cap.qml"),"utf8");
const liveSource=fs.readFileSync(path.join(widgets,"MediaDeckPx7Live.qml"),"utf8");
const textAction=fs.readFileSync(path.join(widgets,"MediaDeckPx7OrbTextAction.qml"),"utf8");
assert.match(capPainter,/const rim=cap.projectedOuterRadius/);
assert.match(deck,/orbMenuCapRadius: recorderMediaGlobe.item\?\.centerCapRadius/);
assert.match(deck,/MediaDeckPx7OrbTextAction\s*\{\s*id: microphoneMode/);
assert.match(deck,/MediaDeckPx7OrbTextAction\s*\{\s*id: microphoneBack/);
assert.match(textAction,/TextHashGlow/);
assert.match(liveSource,/y: parent.height-liveFace.band/);
assert.match(deck,/held: reelRimFeedback.closedGlass \? reelRimFeedback.dome.domeRimHeld/);
assert.match(deck,/if \(rimActive\) deck.paintExternalHoverBleed\(ctx, rimInk\)/);
for(const r of [68,75,95,110,135]) {
 const h=1.4*r, cap=orb.viewPoint(orb.identity(),r*.236,0,r*.695,r).x+3;
 const mode=Math.max(12,h*.1), first=Math.ceil(mode)+2;
 const row=Math.max(0,Math.floor((h/2-cap-first-2)/2));
 assert.ok(row>=4 && first+row*2+2<=h/2-cap);
 assert.ok(Math.ceil(h/2+cap+3)+row<h);
 const band=.74*h/2-cap;
 assert.ok(band>9);
 assert.ok(h*.13+band<=h/2-cap+1e-9);
 assert.ok(h*.13+.74*h-band>=h/2+cap-1e-9);
}

// A raised shell uses the closed globe's exact outer reflection, not its
// opaque body. Both retain the same physical aperture and cap.
const grazing=fs.readFileSync(path.join(widgets,"MediaDeckPx7OrbGrazingRim.qml"),"utf8");
assert.match(body,/MediaDeckPx7OrbGrazingRim\s*\{\s*apertureRadius: globe.apertureRadius/);
assert.match(deck,/visible: !takeMenu.orbShowing\s*sourceComponent: MediaDeckPx7OrbGrazingRim\s*\{\s*apertureRadius: takeReel.wellRadius/);
assert.match(grazing,/createRadialGradient\(0,0,r\*\.63,0,0,r\)/);
assert.match(grazing,/addColorStop\(0,"transparent"\)[\s\S]*addColorStop\(\.54,"#007e96aa"\)/);
assert.equal((grazing.match(/fillRect\(/g)||[]).length,1);
assert.doesNotMatch(grazing,/MouseArea|PointerHandler/);
console.log("PX-7 raised and closed glass share transparent grazing rim without copying the opaque body");
