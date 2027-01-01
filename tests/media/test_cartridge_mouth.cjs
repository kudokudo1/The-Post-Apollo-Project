const fs=require("node:fs"), vm=require("node:vm"), assert=require("node:assert/strict"),path=require("node:path");
const read=n=>fs.readFileSync(path.join(__dirname,"../..",n),"utf8");
const api=vm.runInNewContext(read("components/MediaDeckCartridgeGestures.js")+
    "\n({press,release,operation,exceedsDrag,profile})");
const buttons={feed:4,eject:2,cycle:1}, staged={feed:true,eject:true,cycle:false},
    opticalLoaded={feed:false,eject:true,cycle:true}, shelf={feed:false,eject:true,cycle:false};
const A=Object.freeze({id:"A"}),B=Object.freeze({id:"A"});
const held=api.press(A,4,20,21,buttons,staged);
assert.equal(api.release(held,A,4,buttons,staged,false),"feed");
assert.equal(api.release(held,B,4,buttons,staged,false),"");
assert.equal(api.release(held,A,4,buttons,opticalLoaded,false),"");
assert.equal(api.release(held,A,4,buttons,staged,true),"");
assert.ok(!api.exceedsDrag(held,25,21) && api.exceedsDrag(held,27,21));
assert.equal(api.press(A,4,0,0,buttons,shelf),null);
assert.equal(api.release(api.press(A,2,0,0,buttons,shelf),A,2,buttons,shelf,false),"eject");
assert.equal(api.release(api.press(A,1,0,0,buttons,opticalLoaded),A,1,buttons,opticalLoaded,false),"cycle");
for (const bedH of [5,7,9]) {
    const down=api.profile(bedH,4,1,false),up=api.profile(bedH,4,1,true);
    assert.equal(down.bedY,5);
    assert.equal(up.bedY,9-down.bedY-bedH);
    assert.equal(up.openingTop,9-down.openingTop-4);
    assert.equal(up.insideChassis+down.insideChassis,9);
}
const core=read("components/MediaDeckCartridgeMouth.qml");
const optical=read("widgets/MediaDeckOpticalSourceCartridge.qml");
const px7=read("widgets/MediaDeckW.qml");
const window=read("widgets/CredenzaW.qml");
assert.match(core,/id: bed[\s\S]*id: rail[\s\S]*id: trim[\s\S]*Cartridge\.release/);
assert.match(optical,/MediaDeckCartridgeMouth[\s\S]*onActionRequested/);
assert.doesNotMatch(optical,/MouseArea|ShapePath|showOpening/);
assert.match(px7,/id: px7CassetteMouth[\s\S]*onActionRequested:.*finishPx7MouthAction/);
assert.match(window,/id: shelfTopMediaSlot[\s\S]*outwardUp: true[\s\S]*onEjectRequested:.*ejectCredenzaMedia/);
console.log("PASS shared lower geometry and exact feed/eject/cycle dispatch; Shelf inverted and eject only");
const opticalMount=px7.slice(px7.indexOf("id: opticalSourceCartridge"),px7.indexOf("id: opticalKey",px7.indexOf("id: opticalSourceCartridge")));
const widthExpr=opticalMount.match(/width: (Math\.max\(0,Math\.min\(opticalHousing\.width-20,[\s\S]+?\)\)\))/)[1];
function mounted(caseWidth,discWidth,tapeWidth) {
    return vm.runInNewContext(widthExpr,{opticalHousing:{width:caseWidth},
        deck:{physicalDiscFullDiameter:discWidth,recorderCassetteMouthWidth:tapeWidth},sideClearance:4});
}
assert.equal(mounted(225,129,170)-8,170);
assert.equal(mounted(148,112,105)-8,120);
assert.equal(mounted(148,129,170),128);
assert.match(opticalMount,/bedHeight: px7CassetteMouth\.bedHeight/);
assert.match(window,/id: shelfTopMediaSlot[\s\S]*?y: panel\.y - chassisInset \+ 2/);
assert.match(opticalMount,/fusedLips: true/);
assert.doesNotMatch(window,/fusedLips: true/);
assert.match(core,/objectName: "mediaDeckCartridgeFusedHousing"[\s\S]*MoldedLip \{ y: 1 \}[\s\S]*MoldedLip \{ y: parent.height-height-1 \}[\s\S]*objectName: "mediaDeckCartridgeFusedOpening"/);
assert.match(core,/y: mouth.openingTop \+ 1 \+ \(mouth.openingDepth-height\)\/2/);
console.log("PASS Optical fused lips, full cassette-width aperture and Shelf 2px adjustment.");
