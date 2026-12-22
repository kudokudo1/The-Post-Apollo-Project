const fs=require("node:fs"), assert=require("node:assert/strict"), vm=require("node:vm");
const path=require("node:path");
const read=name=>fs.readFileSync(path.join(__dirname,"../../widgets",name),"utf8");
const antenna=read("MediaDeckTrayWifiAntenna.qml");
const deck=read("MediaDeckW.qml");
const workspace=antenna.slice(antenna.indexOf("id: workspace"), antenna.indexOf("id: radioSwitch"));
const layer=source=>source.match(/WlrLayershell.layer: WlrLayer\.(\w+)/)?.[1];
assert.equal(layer(workspace),"Overlay");
assert.equal(layer(deck),"Overlay");
assert.match(workspace,/function overAssembly\(p\)/);
assert.match(workspace,/socketPress = workspace.overSocket\(hand\)/);
assert.match(workspace,/antenna\.toggleStatus\(\)/);
assert.match(workspace,/gesture===1 && moved && antenna\.pointNearMouth/);
assert.match(workspace,/gesture===3\) antenna\.aimElbow/);
assert.match(workspace,/gesture===4 && preview>=0/);
assert.match(workspace,/Qt\.MiddleButton\) antenna\.setShaftRaised\(false\)/);
assert.match(workspace,/Qt\.RightButton\) antenna\.unplugAntenna\(\)/);
assert.match(workspace,/onWheel: wheel =>/);
assert.match(workspace,/mastForm\.height-mastForm\.headY/);
assert.match(antenna,/workspaceGrip\.onHardware \|\| workspaceGrip\.pressed/);
const hit=workspace.match(/function overSocket\(p\)\s*\{[^}]+\}/)[0];
for(const scale of [.35,.66,1]) {
    const x=734,y=412;
    const socketHit={x:x+scale,y:y-5*scale,width:5*scale,height:10*scale};
    const accepts=vm.runInNewContext("("+hit+")",{socketHit});
    assert.equal(accepts({x:x+3*scale,y}),true);
    assert.equal(accepts({x:x-scale,y}),false,"loose plug lane does not toggle status");
    assert.equal(accepts({x:x+3*scale,y:y+6*scale}),false,"adjacent desktop remains click-through");
}
// Execute the actual workspace bindings: release at any eligible pose must
// draw the same aligned socket point both before and after committing the seat.
const preview=workspace.match(/readonly property bool dockPreview: ([\s\S]+?)\n        readonly property point nose/)[1];
const nose=workspace.match(/readonly property point nose: ([\s\S]+?)\n        readonly property real artScale/)[1];
for (const scale of [.35,.66,1]) {
    const screen={},workMouth={x:734,y:412};
    const mock={workMouth,looseScreen:screen,antennaSeated:false,looseNose:{x:734,y:412+3*scale},
        pointNearMouth:p=>Math.hypot(p.x-workMouth.x,p.y-workMouth.y)<=Math.max(5,8*scale)};
    const binding={antenna:mock,screen,workspaceGrip:{gesture:1,moved:true}};
    binding.dockPreview=vm.runInNewContext(preview,binding);
    assert.equal(vm.runInNewContext(nose,binding),workMouth);
    mock.antennaSeated=true; binding.dockPreview=false;
    assert.equal(vm.runInNewContext(nose,binding),workMouth);
    mock.antennaSeated=false; mock.looseNose={x:734,y:440};
    binding.dockPreview=vm.runInNewContext(preview,binding);
    assert.equal(vm.runInNewContext(nose,binding),mock.looseNose);
}
const finish=read("MediaDeckPx3AntennaHardware.qml");
for (const tint of ["#16051F","#30153E","#472B56"]) {
    assert.ok(finish.match(/const gripBand[\s\S]+?ctx\.fillStyle = gripBand/)[0].includes(tint));
}
console.log("PASS antenna workspace overlay, exposed socket bounds and retained mast dispatch");
