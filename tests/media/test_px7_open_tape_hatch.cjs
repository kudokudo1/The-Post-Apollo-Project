const assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm");
const source=fs.readFileSync("widgets/MediaDeckW.qml","utf8");
const rack=fs.readFileSync("widgets/MediaDeckPx7OpenTapeRack.qml","utf8");
const raised=source.match(/onLidRaisedChanged: (if \(lidRaised && orbPreviewEnabled\)[\s\S]*?\n                \})/)[1];
for(const [face,open] of [["disc",true],["tape",true],["tape",false]]) {
 const ctx={lidRaised:open,orbPreviewEnabled:true,orbMediaFace:face,orbRotation:"original",
    orbRestFace:"original",orbTargetFace:"original",orbReturn:{stop(){}},
    Px7Orb:{nearestFaceDetent:(pose,name)=>pose+"/"+name}};
 vm.runInNewContext(raised,ctx);
 assert.equal(ctx.orbRestFace,open?face:"original");
 assert.equal(ctx.orbTargetFace,open?face:"original");
 assert.equal(ctx.orbRotation,open?"original/"+face:"original");
}
assert.match(source,/tapeHatchReady \? openTapeRack.selectedFace : null/);
assert.match(source,/topHardwareReady: lidRaised && glassSettled && !takeReel.presentationBusy\s+&& !deck.px7TapeRackView/);
assert.match(source,/receipts: px7Cassette.stage === 2 \? deck.px7MagazineTapes : deck.px7Magazine/);
assert.match(source,/onTapeSelected: exactId => deck.selectPx7MagazineTape\(exactId\)/);
assert.match(rack,/acceptedButtons: Qt.MiddleButton/);
assert.match(rack,/selected===slot.receipt|slot.receipt===selected/);
assert.doesNotMatch(rack,/Process|FileView|play\(|\.push\(/);
console.log("PASS back hatch retains actual Tape face, selects only exact magazine receipts and leaves spindle separate");
