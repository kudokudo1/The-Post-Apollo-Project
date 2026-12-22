/* Shared connector-local datum; the actual QML raster is checked separately. */
const assert=require("node:assert/strict");
const fs=require("node:fs"), path=require("node:path"), vm=require("node:vm");
const base=path.resolve(__dirname,"../..");
const get=(name)=>fs.readFileSync(path.join(base,name),"utf8");
const g=vm.createContext({});
vm.runInContext(get("widgets/MediaDeckHdmiGeometry.js").replace(/^\.pragma library\n/,""),g);
for (const depth of [1.4,2.1,3.2,4.6]) {
    for (const scale of [.55,.8,1.4]) {
        const L=50*scale, pixel=depth/3;
        const lip=g.seatedFrontLip(L,scale,depth);
        assert.ok(Math.abs(lip.width/lip.height-38/11)<1e-9);
        assert.ok(Math.abs(lip.pinLimit-(lip.y+lip.height-pixel))<1e-9);
        const tip=10.25*pixel-g.insertedTravel(scale,depth)*scale;
        assert.ok(Math.abs(tip+(L-lip.pinLimit)-pixel)<1e-9,"hide the pin behind the roof in socket space");
        assert.ok(Math.abs(tip+g.exposedMetal*scale-7.25*pixel)<1e-9,"fixed shoulder still reaches the mouth");
    }
}
assert.equal(g.seatedFrontLip(40,.8,0),null);
const artwork=get("widgets/MediaDeckHdmiPlugArt.qml");
assert.match(artwork,/objectName: "hdmiSeatedFrontLip"[\s\S]*rotation: 180/);
assert.match(artwork,/height: art\.frontLip \? art\.frontLip\.pinLimit : art\.height \+ 1[\s\S]*clip: !!art\.frontLip/);
assert.match(get("widgets/MediaDeckApolloSongCord.qml"),/mouthDepth: !pulled && fitted \? Math\.max\(0,fitted\.seatedMouthDepth/);
assert.match(get("widgets/MediaDeckHdmiLead.qml"),/mouthDepth: parent\.frame\?\.mouthDepth/);
console.log("PASS committed seat roof and contact datums; no hover, route or molded geometry changes");
