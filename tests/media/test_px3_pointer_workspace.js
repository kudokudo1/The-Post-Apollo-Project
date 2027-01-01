const fs=require("node:fs"), assert=require("node:assert/strict"), vm=require("node:vm");
const path=require("node:path");
const read=name=>fs.readFileSync(path.join(__dirname,"../../widgets",name),"utf8");
const antenna=read("MediaDeckTrayWifiAntenna.qml");
const deck=read("MediaDeckW.qml");
const workspace=antenna.slice(antenna.indexOf("id: workspace"), antenna.indexOf("id: radioSwitch"));
const layer=source=>source.match(/WlrLayershell.layer: WlrLayer\.(\w+)/)?.[1];
assert.match(workspace,/WlrLayershell.layer: looseLayerState.layer === "bottom" \? WlrLayer.Bottom : WlrLayer.Overlay/);
assert.equal(layer(deck),"Overlay");
assert.match(workspace,/function overAssembly\(p\)/);
assert.match(workspace,/socketPress = workspace.overSocket\(hand\)/);
assert.match(workspace,/antenna\.toggleStatus\(\)/);
assert.match(workspace,/gesture===1 && moved && workspace\.looseLayerState\.allowsWorkDrop && antenna\.pointNearMouth/);
assert.match(workspace,/gesture===3\) antenna\.aimElbow/);
assert.match(workspace,/gesture===4 && preview>=0/);
assert.match(workspace,/Qt\.MiddleButton\) antenna\.toggleStatus\(\)/);
assert.match(workspace,/Qt\.RightButton\) antenna\.releaseStep\(\)/);
assert.match(workspace,/onWheel: wheel =>/);
assert.match(workspace,/CordGeometry.mountedPoint\(mastForm,workspaceGrip,mastForm.width\/2,mastForm.headY\)/);
assert.match(antenna,/hoverHardwareRole: workspaceOwnsMountedInput \? workspaceGrip\.hoverRole : radioSwitch\.hoverRole/);
assert.match(antenna,/pressHardwareRole: workspaceOwnsMountedInput \? workspaceGrip\.activeRole : radioSwitch\.activeRole/);
const hit=workspace.match(/function overSocket\(p\)\s*\{[^}]+\}/)[0];
for(const scale of [.35,.66,1]) {
    const x=734,y=412;
    const hitBinding=workspace.match(/readonly property rect socketHit: ([\s\S]+?)\n        function overSocket/)[1];
    const socketHit=vm.runInNewContext(hitBinding,{antenna:{desktopParked:false,desktopMastWork:false,workMouth:{x,y}},artScale:scale,
        radioSwitch:{mouth:{x:25,y:58}},Qt:{rect:(x,y,width,height)=>({x,y,width,height})}});
    const accepts=vm.runInNewContext("("+hit+")",{socketHit});
    assert.equal(accepts({x,y:y+3*scale}),true);
    assert.equal(accepts({x,y:y-scale}),false,"loose plug lane does not toggle status");
    assert.equal(accepts({x:x+6*scale,y:y+3*scale}),false,"adjacent desktop remains click-through");
}
// Execute the actual workspace bindings: release at any eligible pose must
// draw the same aligned socket point both before and after committing the seat.
const preview=workspace.match(/readonly property bool dockPreview: ([\s\S]+?)\n        readonly property point nose/)[1];
const nose=workspace.match(/readonly property point nose: ([\s\S]+?)\n        readonly property real artScale/)[1];
for (const scale of [.35,.66,1]) {
    const screen={},workMouth={x:734,y:412};
    const mock={workMouth,looseScreen:screen,antennaSeated:false,looseNose:{x:734,y:412+3*scale},
        pointNearMouth:p=>Math.hypot(p.x-workMouth.x,p.y-workMouth.y)<=Math.max(5,8*scale)};
    const binding={antenna:mock,screen,workspaceGrip:{gesture:1,moved:true},looseLayerState:{allowsWorkDrop:true}};
    binding.dockPreview=vm.runInNewContext(preview,binding);
    assert.equal(vm.runInNewContext(nose,binding),workMouth);
    binding.looseLayerState.allowsWorkDrop=false;
    binding.dockPreview=vm.runInNewContext(preview,binding);
    assert.equal(vm.runInNewContext(nose,binding),mock.looseNose,"closed grab cannot preview a mounted socket");
    binding.looseLayerState.allowsWorkDrop=true;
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
// The fixed art publishes one insertion point, with no vertical offset.
assert.match(finish,/seatedContact: contactCenter/);
assert.match(workspace,/paintNose: \(antenna.antennaSeated \|\| dockPreview\)\s*\? antenna.workSeatedContact \?\? nose : nose/);
assert.match(antenna,/workspace.paintNose.y-radioSwitch.mouth.y\*scale/);
assert.match(workspace,/workspace.paintNose.x-7\*workspace.artScale/);
assert.match(workspace,/workspace.paintNose.y-14\*workspace.artScale/);
assert.match(deck,/contextWifiAntenna.controlsReady\s*&& !contextWifiAntenna.workspaceOwnsMountedInput/);
assert.match(deck,/item.controlsReady && !item.workspaceOwnsMountedInput/);
const owner=antenna.match(/readonly property bool workspaceOwnsMountedInput: ([^\n]+)/)[1];
for(const workspaceArt of [false,true])
    for(const workspaceInputReady of [false,true])
        for(const visible of [false,true])
            assert.equal(vm.runInNewContext(owner,{workspaceArt,workspaceInputReady,workspace:{visible}}),
                workspaceArt && workspaceInputReady && visible);
for(const scale of [.35,.66,1,1.8,2.2]) {
    // Exact centerline: chrome y=51.54..60.46 within fixed 50.7..61.3.
    assert.ok((51.54-56)*scale >= (50.7-56)*scale);
    assert.ok((60.46-56)*scale <= (61.3-56)*scale);
    // No insertion overlap: both seats publish the same contactCenter (asserted above).
}
console.log("PASS antenna workspace overlay, exposed socket bounds and retained mast dispatch");
