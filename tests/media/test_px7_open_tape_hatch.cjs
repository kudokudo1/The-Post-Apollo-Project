const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const source=fs.readFileSync("widgets/MediaDeckW.qml","utf8");
const rack=fs.readFileSync("widgets/MediaDeckPx7OpenTapeRack.qml","utf8");
const geometry=fs.readFileSync("widgets/MediaDeckPx7OrbGeometry.js","utf8").replace(/^\.pragma library\s*/,"");
const Orb=vm.runInNewContext(geometry+"\n({initialRestState,rememberRestState,faceHome,axis,multiply,nearestFace,nearestFaceDetent,gestureMedia,drag,viewTwistDelta,point})");
const functions=source.slice(source.indexOf("                function targetOrbFace("),
    source.indexOf("                readonly property bool orbInputReady:"))
    +source.slice(source.indexOf("                function returnToOrbMediaFace("),
        source.indexOf("                readonly property string miniStock:"));
const initial=(name)=>source.match(new RegExp("^\\s*property (?:var|string) "+name+": (.+)$","m"))[1];
function reopen(deck) {
    let lowered=0,stops=0,restarts=0;
    const ctx={deck,Px7Orb:Orb,liftAfterOrbInput:false,orbInMotion:false,
        closeStackPending:false,lidRaised:false,glassSettled:true,orbPreviewEnabled:true,
        takeReel:{presentationBusy:false,lowerStack(){lowered++;}},
        lensCoast:{stop(){stops++;}},orbReturn:{stop(){},restart(){restarts++;}}};
    for(const field of ["orbRotation","orbRestFace","orbTargetFace"])
        ctx[field]=vm.runInNewContext(initial(field),ctx);
    Object.defineProperties(ctx,{
        orbDisplayedRotation:{get(){return ctx.orbRotation;}},
        orbSettingsMode:{get(){return ["mic","output"].includes(ctx.orbRestFace);}},
        orbMediaFace:{get(){return deck.px7OrbSession.mediaFace;}}
    });
    ctx.takeMenu=ctx;
    vm.runInNewContext(functions,ctx);
    ctx.counts=()=>[lowered,stops,restarts];
    return ctx;
}
function samePose(a,b) { assert.ok(Math.abs(a.reduce((sum,n,i)=>sum+n*b[i],0))>0.999999); }
function settled(ctx,face, roll) {
    // Real geometry: emulate a gesture ending at a rolled detent.
    ctx.orbRotation=Orb.multiply(Orb.axis(0,0,1,roll),Orb.faceHome(face));
    const nearest=Orb.nearestFace(ctx.orbRotation,ctx.orbRestFace,true,true);
    assert.equal(nearest,face);
    ctx.targetOrbFace(nearest,true);
    ctx.commitOrbPose();
    samePose(ctx.orbRotation,ctx.deck.px7OrbSession.rotation);
}
const deck={px7TapeRackView:false,px7OrbSession:Orb.initialRestState()};
let lastMediaPose=deck.px7OrbSession.mediaRotation;
for(const [face,roll] of [["tape",Math.PI],["disc",Math.PI/2],["tape",Math.PI/2],
                         ["mic",Math.PI],["output",3*Math.PI/2]]) {
    let ctx=reopen(deck);
    settled(ctx,face,roll);
    const expected=ctx.orbRotation.slice();
    if(face==="disc" || face==="tape") lastMediaPose=expected;
    // Ordinary cap closes this exact face, not another media side.
    ctx.closeMenu();
    assert.deepEqual(ctx.counts(),[1,1,1]);
    samePose(deck.px7OrbSession.rotation,expected);
    for(let cycle=0;cycle<2;cycle++) {
        ctx=reopen(deck);
        assert.equal(ctx.orbRestFace,face);
        assert.equal(ctx.orbTargetFace,face);
        samePose(ctx.orbRotation,expected);
        if(face==="disc" || face==="tape") {
            assert.equal(deck.px7TapeRackView,face==="tape");
            ctx.toggleLidFromCap();
            assert.equal(ctx.lidRaised,true);
            samePose(ctx.orbRotation,expected);
            assert.equal(ctx.counts()[2],0,"opening the hatch cannot restart a detent");
            ctx.toggleLidFromCap();
            assert.equal(ctx.lidRaised,false);
        }
        ctx.closeMenu();
        assert.equal(ctx.counts()[0],1);
    }
    samePose(deck.px7OrbSession.mediaRotation,lastMediaPose);
}
// Settings hatch is an explicit alternate gesture: exact previous media
// orientation is restored, rather than the home pose or a stale deck flag.
let ctx=reopen(deck);
const priorMedia=deck.px7OrbSession.mediaFace;
ctx.orbInMotion=true;
ctx.toggleLidFromCap();ctx.closeMenu();ctx.returnToOrbMediaFace();
assert.deepEqual(ctx.counts(),[0,0,0]);
ctx.orbInMotion=false;
ctx.toggleLidFromCap();
assert.equal(ctx.lidRaised,false);
assert.equal(ctx.liftAfterOrbInput,true);
assert.equal(ctx.orbTargetFace,priorMedia);
samePose(ctx.orbReturnTo,lastMediaPose);
const completion=source.match(/onFinished: \{\s*(takeMenu\.commitOrbPose\(\);[\s\S]*?)\n                    \}\n                \}/)[1];
vm.runInNewContext(completion,ctx);
assert.equal(ctx.liftAfterOrbInput,false);
assert.equal(ctx.lidRaised,true);
samePose(ctx.orbRotation,lastMediaPose);
assert.doesNotMatch(source,/onLidRaisedChanged:.*(?:orbRotation|orbReturn)/);
assert.match(source,/onFinished: \{\s*takeMenu.commitOrbPose\(\);/);
assert.match(source,/property var px7OrbSession: Px7Orb.initialRestState\(\)/);
assert.match(source,/tapeHatchReady \? openTapeRack.selectedFace : null/);
assert.match(source,/topHardwareReady: lidRaised && glassSettled && !takeReel.presentationBusy\s+&& !deck.px7TapeRackView/);
assert.match(source,/receipts: px7Cassette.stage === 2 \? deck.px7MagazineTapes : deck.px7Magazine/);
assert.match(source,/onTapeSelected: exactId => deck.selectPx7MagazineTape\(exactId\)/);
assert.match(rack,/acceptedButtons: Qt.MiddleButton/);
assert.match(rack,/selected===slot.receipt|slot.receipt===selected/);
assert.doesNotMatch(rack,/Process|FileView|play\(|\.push\(/);
console.log("PASS back hatch retains actual Tape face, selects only exact magazine receipts and leaves spindle separate");

// Actual gesture math: preserve the selected face through a complete
// screen-local rim sweep, in both directions, on each physical face.
const faceNormals={disc:[0,0,1],tape:[0,0,-1],mic:[1,0,0],output:[-1,0,0]};
for (const face of Object.keys(faceNormals)) for (const direction of [-1,1]) {
    let q=Orb.faceHome(face),turn=0;
    for (let degree=1;degree<=360;degree++) {
        const a=direction*(degree-1)*Math.PI/180,b=direction*degree*Math.PI/180;
        const next=Orb.gestureMedia(q,90*Math.cos(a),90*Math.sin(a),90*Math.cos(b),90*Math.sin(b),100);
        turn+=Orb.viewTwistDelta(q,next);q=next;
        assert.equal(Orb.nearestFace(q,face,true,true),face);
        assert.ok(Orb.point(q,...faceNormals[face]).z>.985,"rim spin must retain the facing normal");
        assert.ok(Math.abs(Math.hypot(...q)-1)<1e-9);
    }
    assert.ok(direction*turn>6.2 && direction*turn<6.7,"complete sweep follows the pointer");
}
// A long chord across the face continues to roll in 3D, including if the
// gesture starts near the rim, rather than accumulating a latched twist.
let across=Orb.faceHome("disc");
for(let x=-105;x<103;x+=8) across=Orb.gestureMedia(across,x,-47,x+8,-47,116);
assert.ok(Orb.point(across,0,0,-1).z>.98);
assert.equal(Orb.nearestFace(across,"disc",true,true),"tape");
// One uninterrupted drag can combine an outer quarter spin and a pull
// across the centre: the latter must still rotate into another face.
let transition=Orb.faceHome("disc");
for(let degree=1;degree<=90;degree++) {
    const a=(degree-1)*Math.PI/180,b=degree*Math.PI/180;
    transition=Orb.gestureMedia(transition,90*Math.cos(a),90*Math.sin(a),90*Math.cos(b),90*Math.sin(b),100);
}
assert.ok(Orb.point(transition,0,0,1).z>.985);
assert.ok(Math.abs(Orb.viewTwistDelta(Orb.faceHome("disc"),transition))>1.5);
for(let y=90;y>-90;y-=5) transition=Orb.gestureMedia(transition,0,y,0,y-5,100);
assert.equal(Orb.nearestFace(transition,"disc",true,true),"tape");
const neutral=Orb.faceHome("disc");
samePose(Orb.gestureMedia(neutral,0,0,10,0,100),Orb.drag(neutral,17.5,0,100));
assert.equal(Orb.gestureMedia(neutral,NaN,0,10,0,100),neutral);
assert.equal(Orb.gestureMedia(neutral,1,1,1,1,100),neutral);
assert.match(source,/Px7Orb\.gestureMedia\(takeMenu\.orbRotation,\s*previous\.x-width\/2,previous\.y-height\/2,\s*at\.x-width\/2,at\.y-height\/2,takeReel\.wellRadius\)/);
console.log("PASS one PX7 face/roll gesture: four faces, both directions, rim spin and continuous radial roll");
