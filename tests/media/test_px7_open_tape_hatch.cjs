const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const source=fs.readFileSync("widgets/MediaDeckW.qml","utf8");
const rack=fs.readFileSync("widgets/MediaDeckPx7OpenTapeRack.qml","utf8");
const geometry=fs.readFileSync("widgets/MediaDeckPx7OrbGeometry.js","utf8").replace(/^\.pragma library\s*/,"");
const Orb=vm.runInNewContext(geometry+"\n({initialRestState,rememberRestState,faceHome,axis,multiply,nearestFace,nearestFaceDetent})");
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
