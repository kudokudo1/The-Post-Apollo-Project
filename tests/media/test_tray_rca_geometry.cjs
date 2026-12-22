// Source contract for the isolated RCA visual components. No routes or device API.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const root=path.resolve(__dirname,"../..");
const box={};
vm.runInNewContext(fs.readFileSync(path.join(root,"widgets/MediaDeckRcaGeometry.js"),"utf8").replace(/^\.pragma library\n/,""),box);
const p=box.bankPlacement(56.3,249.6,289,17.6);
assert.ok(p);
assert.equal(p.left,61.3);
assert.ok(Math.abs(p.right-134.9)<1e-9);
assert.deepEqual(Array.from(p.centers,n=>n.toFixed(1)), ["70.1","98.1","126.1"]);
assert.equal(box.bankPlacement(36,87,170,17.6),null); // don't squeeze into existing hardware
assert.equal(box.bankPlacement(36,289,150,17.6),null);
assert.equal(box.bankPlacement(NaN,200,289,17.6),null);
assert.equal(box.channels.map(row=>row.color).join(","),"red,yellow,white");
assert.equal(box.channels.map(row=>row.label).join(","),"Right audio,Composite video,Left audio");
assert.equal(box.physicalMatch("rca","rca"),true);
for (const kind of ["analog","usb-c","speaker","mic","",null]) {
    assert.equal(box.physicalMatch("rca",kind),false);
    assert.equal(box.physicalMatch(kind,"rca"),false);
}
const art=fs.readFileSync(path.join(root,"widgets/MediaDeckRcaConnector.qml"),"utf8");
// Crown is segmented, grounded and painted only before insertion.
const crown=art.slice(art.indexOf("if (!connector.seated)"),art.indexOf("        Connections {"));
assert.match(crown,/const metal=silver\(1\.9,12\.1\)/);
assert.match(crown,/ctx\.fillRect\(1\.9,8\.3,10\.2,3\.2\)/);
assert.match(crown,/const prongs = \[/);
assert.match(crown,/for \(const part of prongs\)[\s\S]+ctx\.fillStyle=silver\(part\.x,part\.x\+part\.w\)/);
// The independent, continuous center pin matches the exposed TRS pin.
const contact=art.slice(art.indexOf('objectName: "rcaCenterContact"'),art.indexOf("id: socketMount"));
assert.match(contact,/width: 2\.4/);
assert.match(contact,/height: Jack\.trsPinLength - Jack\.barrelPaintedShoulder/);
assert.match(contact,/x: \(connector.width - width\) \/ 2/);
assert.match(contact,/y: bushingY - height/);
assert.match(contact,/visible: connector\.plugFace && !!connector\.spec && !connector\.seated/);
assert.match(contact,/orientation: Gradient.Horizontal/);
assert.deepEqual(Array.from(contact.matchAll(/GradientStop \{ position: [\d.]+; color: "(#[a-f0-9]{6})" \}/g), m=>m[1]),
    ["#4f505a","#dadbe0","#9296a2","#e9e9e9","#464754"]); // no channel tint on metal
assert.match(art,/readonly property real plugShoulder: 10/);
assert.match(art,/width: Jack.barrelSpan/);
const icons=path.join(root,"assets/icons");
const withoutColors=s=>s.replace(/#[0-9a-f]{6}/gi,"COLOR");
const donor=withoutColors(fs.readFileSync(path.join(icons,"hifi-underbody-jack.svg"),"utf8"));
for(const key of ["right","video","left"])
   assert.equal(withoutColors(fs.readFileSync(path.join(icons,`hifi-rca-${key}-barrel.svg`),"utf8")),donor);
const socket=fs.readFileSync(path.join(icons,"hifi-fixed-jack-socket.svg"),"utf8");
for (const key of ["right","video","left"]) {
   assert.equal(withoutColors(fs.readFileSync(path.join(icons,`hifi-rca-${key}-socket.svg`),"utf8")),withoutColors(socket));
}
for (const part of ["socket","barrel"]) {
   assert.match(fs.readFileSync(path.join(icons,`hifi-rca-left-${part}.svg`),"utf8"),/#DCF3FA/);
}
assert.match(art,/sourceComponent: MediaDeckJackSocket \{/);
assert.match(art,/horizontal: true/);
const wide=box.bankPlacement(56.3,249.6,289,22);
assert.ok(wide);
assert.ok(Math.abs(wide.right-139.3)<1e-9);
assert.doesNotMatch(art,/MouseArea|TapHandler|audioSignal|publishAudioCable/);
const lead=fs.readFileSync(path.join(root,"widgets/MediaDeckRcaLead.qml"),"utf8");
assert.match(lead,/MediaDeckApolloSongCord \{/);
assert.match(lead,/seated: assembly.parent.pinSeated/);
assert.doesNotMatch(lead,/publishDataPair|publishAudioCable|MouseArea|TapHandler/);
const typed={};
vm.runInNewContext(fs.readFileSync(path.join(root,"widgets/MediaDeckTypedCordPolicy.js"),"utf8").replace(/^\.pragma library\n/,""),typed);
const all=["right","video","left","usb-c","analog","hdmi"];
for (const channel of all.slice(0,3)) {
    const kind=box.fittingKind(channel);
    const rows=all.map((profile,i)=>({key:profile,visible:true,kind:box.fittingKind(profile)||profile,seat:{x:i*28,y:0}}));
    for (const candidate of all) {
        assert.equal(!!typed.admitted(rows,{},candidate,kind,"loose"),candidate===channel);
    }
    assert.equal(typed.admitted(rows,{[channel]:"first"},channel,kind,"loose"),null);
    assert.equal(typed.admitted(rows,{[channel]:"first"},channel,kind,"first").key,channel);
    rows.find(row=>row.key===channel).visible=false;
    assert.equal(typed.admitted(rows,{[channel]:"first"},channel,kind,"first"),null);
}
console.log("RCA triad geometry, roles, exact visual fit and paint-only isolation passed");
