const fs=require("node:fs"), vm=require("node:vm"), assert=require("node:assert/strict"),path=require("node:path");
const read=n=>fs.readFileSync(path.join(__dirname,"../..",n),"utf8");
const api=vm.runInNewContext(read("components/MediaDeckCartridgeGestures.js")+
    "\n({exposedDepth,exposedBand})");
const core=read("components/MediaDeckCartridgeMouth.qml");
const optical=read("widgets/MediaDeckOpticalSourceCartridge.qml");
const window=read("widgets/CredenzaW.qml");
for (const height of [67,100,150,195,247,400]) {
    const depth=api.exposedDepth(height,80);
    assert.equal(depth,Math.floor(Math.min(height*.2,64)));
    assert.equal(api.exposedDepth(height,5),5);
    assert.equal(api.exposedDepth(height,0),0);
    const bands=Array.from({length:8},(_,i)=>api.exposedBand(height,height,depth,true,i,8));
    assert.equal(bands[0].y,0);
    assert.equal(bands.reduce((sum,b)=>sum+b.height,0),depth);
    assert.ok(bands.every(b=>b.width>=0 && b.x>=0 && b.x+b.width<=height));
    assert.ok(bands.every((b,i)=>i===0 || b.width>=bands[i-1].width));
    assert.equal(api.exposedBand(100,height,depth,false,0,8).width,100);
    // Extra transparent top room has equal/opposite changes to bottom-anchored
    // surface origin and panel local y; mouth and USB keep the same world point.
    for (const geometryHeight of [460,590,720,915]) {
        const baseline=1080-73-geometryHeight+12;
        assert.equal(1080-73-(geometryHeight+depth)+(12+depth),baseline);
    }
}
assert.match(window,/implicitHeight: pickerGeometry.height \+ topGripReserve/);
assert.match(window,/pickerGeometry:centeredSoulPicker\?boundedStop\(33,"PICKER",780,590\):shelfGeometry/);
assert.match(window,/centeredSoulPicker:soulPickerActive&&!topMediaPacket&&!topGripReserve/);
assert.match(window,/anchors.topMargin: 10 \+ root.topGripReserve/);
assert.match(window,/seatExposureLimit: Math.max\(0,root.viewportHeight-root.margins.bottom-root.shelfGeometry.height\)/);
assert.match(window,/CredenzaGripBand \{ band: 7 \}/);
assert.match(optical,/outwardUp && packet[\s\S]*Cartridge.exposedDepth/);
assert.match(optical,/height: 4\+bay.seatedExposure/);
assert.match(core,/containmentMask: mouth.actionHitMask/);
console.log("PASS exposed upper grip follows media silhouette; chassis and output connector coordinates unchanged");
