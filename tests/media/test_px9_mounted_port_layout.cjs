const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const repo=path.join(__dirname,"../..");
const js=fs.readFileSync(path.join(repo,"widgets/MediaDeckOpticalPortLayout.js"),"utf8");
const qml=fs.readFileSync(path.join(repo,"widgets/MediaDeckW.qml"),"utf8");
const model=vm.runInNewContext(js.replace(/^\.pragma library/,"")+"\n({fit,coordinates,hdmiLeft,hdmiOverhead,dockGap,flatBottom})");
function envelopes(w,h,openerHeight,scale) {
    const usbWidth=Math.max(15,33*scale), halfPlug=30*scale/2;
    const cut=model.coordinates(w,h,openerHeight,usbWidth);
    const opener=[cut.openerTop,cut.openerTop+openerHeight];
    const head=(c)=>[c-halfPlug,c+halfPlug];
    const [red,yellow,white,speaker]=[cut.red,cut.yellow,cut.white,cut.speaker].map(head);
    assert.ok(red[1]<=h-2);
    assert.ok(red[0]-yellow[1]>=2-1e-8);
    assert.ok(yellow[0]-white[1]>=2-1e-8);
    assert.ok(speaker[0]-opener[1]>=2-1e-8);
    assert.ok(opener[0]>=10);
    assert.ok(h-cut.red>17.28);
    assert.ok(white[0]-speaker[1]>=2-1e-8);
    assert.ok(speaker[0]>=10);
    // Full W-20 swept media lane, even for exact disc and sideways tape
    // receipts already larger than the currently selected disc.
    assert.ok(cut.usbCenter-usbWidth/2>=-model.dockGap+2);
    assert.ok(cut.usbCenter+usbWidth/2<=10-2);
    assert.ok(cut.lineCenter-halfPlug>=w-10+1);
    assert.ok(model.hdmiLeft+Math.max(18,usbWidth*1.15)<=w-10);
}
for(const [w,h] of [[148,168],[289,260],[289,417]]) {
    for (const o of [24,37,42]) for(const scale of [.24,.6,.8]) envelopes(w,h,o,scale);
    const fit=model.fit(w,h+46,h>260 ? 46 : 50,46,w+24+46,46,42);
    assert.equal(fit.height,h);
    assert.equal(fit.top,46);
}
assert.equal(model.coordinates(148,168,42,26.4).openerTop,12);
assert.equal(model.coordinates(289,260,42,26.4).openerTop,104);
assert.equal(model.fit(148,213,53,46,218,46,42),null); // no safe vertical expansion
assert.equal(model.fit(148,214,70,46,200,46,42),null); // old 6px dock is too narrow
assert.equal(model.fit(148,214,70,46,218,46,42)?.height,168);
assert.match(qml,/import "MediaDeckOpticalPortLayout.js" as OpticalPorts/);
assert.match(qml,/opticalPortCandidate: OpticalPorts.fit\(opticalWidth,opticalBottom/);
assert.match(qml,/opticalPortPose === null\) opticalPortPose = opticalPortCandidate \?\? false/);
assert.match(qml,/opticalPortPlan: opticalPortPose === false \? null\s*: opticalPortPose \?\? opticalPortCandidate/);
assert.match(qml,/onOpticalPortCandidateChanged:[\s\S]*if \(!opticalOpen \|\| !opticalPortPose\) return;[\s\S]*else opticalOpen = false/);
assert.match(qml,/onProgressChanged: if \(progress === 0 && !deck.opticalOpen\) deck.opticalPortPose = null/);
assert.match(qml,/opticalRevealGap: Math.round\(opticalDockGap \* opticalMotion.progress\)/);
assert.match(qml,/hdmiPort\(opticalHdmiOut, "optical:hdmi", "out", deck.opticalFixedPorts \? 180 : -90, deck\)/);
assert.match(qml,/key:"optical:usb-c"[\s\S]*angle:opticalFixedPorts \? 0 : 180, dataRole:"rx", dataEpoch:opticalUsbEpoch/);
assert.match(qml,/id:"optical:line-out",role:"out",angle:0/);
assert.match(qml,/id: opticalSpeakerOut[\s\S]*Physical speaker connector only; no signal route/);
assert.doesNotMatch(qml,/key:\s*"optical:speaker|id:\s*"optical:speaker/);
assert.match(qml,/height: deck.opticalHeight\b/);
assert.match(qml,/opticalFlatBottom\?\.openingWidth \?\? opticalWidth-20/);
assert.match(qml,/Math.min\(deck.opticalMouthWidthLimit,Math.max\(/);
assert.equal(model.flatBottom(148),null);
assert.equal(model.flatBottom(279),null);
for(const w of [280,289]) {
    const flat=model.flatBottom(w), edge=(w-flat.openingWidth)/2;
    assert.ok(flat.openingWidth>=195+8);
    assert.ok(flat.openingWidth>=132.5+8); // reference sideways cassette
    assert.ok(flat.usbCenter-13.2>=10-1e-8);
    assert.ok(flat.usbCenter+13.2+2<=edge+1e-8);
    assert.ok(flat.lineCenter-12-2>=w-edge-1e-8);
    assert.ok(flat.lineCenter+12<=w-10);
}
assert.match(qml,/id: opticalLowerEdge[\s\S]*?visible: deck.opticalFixedPorts && !deck.opticalFlatBottom/);
assert.match(qml,/id: px7LooseTape[\s\S]*?wheelRotationEnabled: true/);
assert.match(qml,/!\[1,3\].includes\(turn\)[\s\S]*?opticalCanStageCartridge\(object.height,object.width\)/);
assert.match(fs.readFileSync(path.join(repo,"widgets/MediaDeckLooseCassette.qml"),"utf8"),
    /onWheel:[\s\S]*?window.rotateLoose\(wheel.angleDelta.y\)/);
// Run the real Optical first branch for a cassette too wide face-on but
// fitting end-first, rather than approximating the insertion predicate.
const targetSource=qml.match(/function cassetteBayTarget\(which, object\) \{([\s\S]*?)\n        if \(px7LooseTape.turned\)/)[1];
const screen={}, tape={id:"test-tape",folder:"/synthetic",width:225.5,height:132.5};
const loose={token:tape,quarterTurns:0,parkedOutput:screen};
const target=vm.runInNewContext("(function(which,object){"+targetSource+"})",{
    opticalCartridgeMouth:()=>({x:144.5,y:260}),px7LooseTape:loose,screen,
    opticalCartridgeCdHover:false,PhysicalCassette:{valid:item=>item===tape},
    opticalCanStageCartridge:w=>w<=model.flatBottom(289).openingWidth-8,
    opticalCassetteMagazine:[],opticalCassetteLimit:4,Qt:{rect:(x,y,width,height)=>({x,y,width,height})}
});
assert.equal(target("OPTICAL",tape),null);
for (const turn of [1,3]) {
    loose.quarterTurns=turn;
    const goal=target("OPTICAL",tape);
    assert.equal(goal.turn,turn);
    assert.equal(goal.rect.width,tape.height);
    assert.equal(goal.rect.height,tape.width);
}
console.log("PASS production PX-9 packing, unchanged connector custody, ordinary disc/sideways cassette sweep, distinct passive speaker, and constrained-output fallback");
