const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm"),assert=require("node:assert/strict");
const read=name=>fs.readFileSync(path.join(__dirname,"../../widgets",name),"utf8");
const paint=read("MediaDeckLooseMediaShadow.qml");
assert.match(paint,/import "MediaDeckElevationLighting.js" as Lighting/);
assert.match(paint,/Lighting.profile\(elevation,0,false\)/);
assert.match(paint,/Qt.alpha\(Colors.dark,cast.light.alpha\*density\)/);
assert.match(paint,/color: "transparent"/);
assert.match(paint,/enabled: false/);
assert.doesNotMatch(paint,/ShaderEffect|DropShadow|Canvas|MouseArea|PointerHandler|HoverHandler/);
const profile=vm.runInNewContext(read("MediaDeckElevationLighting.js")+"\nprofile");
const low=profile(0,0,false),high=profile(.55,0,false);
assert.ok(high.spread>low.spread && high.alpha<low.alpha);
assert.ok(low.dx<0 && low.dy>0 && high.dx<0 && high.dy>0);
for(const [name,where] of [
    ["MediaDeckEjectedTakeDisc.qml","id: outletClip"],
    ["MediaDeckLooseCassette.qml","clip:window.departureClipped"],
    ["MediaDeckDesktopMediaScene.qml","component Carrier: Item"]
]) {
    const src=read(name),i=src.indexOf(where),j=src.indexOf("MediaDeckLooseMediaShadow",i);
    assert.ok(i>=0 && j>i && j-i<900,`${name}: shadow painted with its carrier, not in the input mask`);
}
console.log("PASS loose media uses shared light, passive silhouettes, existing mouth clips and two elevation tiers");
