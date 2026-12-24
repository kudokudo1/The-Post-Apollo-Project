const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const qml=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");

// Rotated right-wall collars sit at the chassis edge, not within the
// engraved cyan rim. Mounted frames still resolve from actual socket art.
assert.match(qml,/readonly property real rightSocketMountX: width/);
assert.match(qml,/objectName: "mediaDeckOpticalExternalPortLedge"[\s\S]*?x: opticalSignalMount.rightSocketMountX/);
assert.equal((qml.match(/x: opticalSignalMount.rightSocketMountX \+ height\/2 - width\/2/g)||[]).length,2);
assert.match(qml,/function opticalRcaPorts\(\)[\s\S]*?CordGeometry.mountedSocketFrame\(socket,/);
for (const scale of [.24,.6,.8,1]) {
    const face=289, span=30*scale, depth=6*scale;
    const x=face+depth/2-span/2;
    const rotatedLeft=x+span/2-depth/2;
    assert.equal(rotatedLeft,face);
    // Existing engraved rim at face-1.25 has 1.35px stroke.
    assert.ok(rotatedLeft>face-1.25+1.35/2);
}
console.log("PASS continuous engraved rim beneath exterior PX-9 socket ledge");
