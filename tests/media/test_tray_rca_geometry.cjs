// Source contract for the isolated RCA visual components. No routes or device API.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root=path.resolve(__dirname,"../..");
const box={};
vm.runInNewContext(fs.readFileSync(path.join(root,"widgets/MediaDeckRcaGeometry.js"),"utf8").replace(/^\.pragma library\n/,""),box);
const p=box.bankPlacement(56.3,249.6,289);
assert.ok(p);
assert.equal(p.left,61.3);
assert.equal(p.right,131.3);
assert.equal(p.centers.join(","),"68.3,96.3,124.3");
assert.equal(box.bankPlacement(36,87,170),null); // don't squeeze into existing hardware
assert.equal(box.bankPlacement(36,289,150),null);
assert.equal(box.bankPlacement(NaN,200,289),null);
assert.equal(box.channels.map(row=>row.color).join(","),"red,yellow,white");
assert.equal(box.channels.map(row=>row.label).join(","),"Right audio,Composite video,Left audio");
assert.equal(box.physicalMatch("rca","rca"),true);
for (const kind of ["analog","usb-c","speaker","mic","",null]) {
    assert.equal(box.physicalMatch("rca",kind),false);
    assert.equal(box.physicalMatch(kind,"rca"),false);
}
const art=fs.readFileSync(path.join(root,"widgets/MediaDeckRcaConnector.qml"),"utf8");
assert.match(art,/const center=silver\(5\.8,8\.2\)/); // pin stays silver for every channel
assert.match(art,/ctx\.fillRect\(5\.8,1\.5,2\.4,4\.7\)/); // continuous center pin
assert.match(art,/ctx\.fillRect\(1\.9,8\.3,10\.2,3\.2\)/); // base of grounded crown
assert.match(art,/const prongs = \[/); // the exposed shield is segmented
const metal=art.slice(art.indexOf("if (!connector.seated)"),art.indexOf("sourceComponent: MediaDeckJackBarrel"));
assert.match(metal,/const prongs/);
assert.match(metal,/ctx\.fillRect\(5\.8,1\.5,2\.4,4\.7\)/);
assert.match(art,/readonly property real plugShoulder: 10/);
assert.match(art,/width: Jack.barrelSpan/);
const icons=path.join(root,"assets/icons");
const withoutColors=s=>s.replace(/#[0-9a-f]{6}/gi,"COLOR");
const donor=withoutColors(fs.readFileSync(path.join(icons,"hifi-underbody-jack.svg"),"utf8"));
for(const key of ["right","video","left"])
   assert.equal(withoutColors(fs.readFileSync(path.join(icons,`hifi-rca-${key}-barrel.svg`),"utf8")),donor);
assert.doesNotMatch(art,/MouseArea|TapHandler|audioSignal|publishAudioCable/);
console.log("RCA triad geometry, roles, exact visual fit and paint-only isolation passed");
