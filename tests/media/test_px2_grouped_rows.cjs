const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const root=path.resolve(__dirname,"../../widgets");
const source=fs.readFileSync(path.join(root,"MediaDeckUtilityCaps.js"),"utf8").replace(/^\.pragma library/,"");
const C=vm.runInNewContext(source+"\n({instrumentCaps,factoryInventory,inventoryValid,exchangeInstrumentCap,definition,accidentals});");
const px1=C.instrumentCaps("px1"),px2=C.instrumentCaps("px2");
assert.equal(px1.length+px2.length,120);
assert.deepEqual(Array.from(px2.slice(46,56),c=>c.engraving),["1","2","3","4","5","6","7","8","9","0"]);
assert.ok(px1.slice(46,56).every(c=>c.engraving===undefined));
for(let n=46;n<56;n++) {
    assert.equal(px2[n].id,"px2:"+n); assert.equal(px2[n].fit,"key-small");
    assert.equal(px2[n].action,"note"); assert.equal(px2[n].noteIndex,C.accidentals[n-46]);
    assert.equal(px2[n].label,px1[n].label);
}
const initial=C.factoryInventory(),lift=C.exchangeInstrumentCap(initial,"px2",46);
const exchanged=C.exchangeInstrumentCap(lift,"px2",47);
assert.equal(exchanged.orders.px2[47],"px2:46");
assert.equal(C.definition(exchanged.orders.px2[47]).engraving,"1");
assert.ok(C.inventoryValid(exchanged));
assert.ok(C.inventoryValid(initial));
const bed=fs.readFileSync(path.join(root,"MediaDeckKeyboardPreview.qml"),"utf8");
assert.match(bed,/y: \(bed.sequencerLayout \? 2 : 1\)\*face.cellHeight\+2/);
assert.match(bed,/height: \(bed.sequencerLayout \? 1 : 2\)\*face.cellHeight-4/);
assert.match(bed,/y: \(bed.sequencerLayout \? face.cellHeight : 0\)\+\(face.cellHeight-height\)\/2/);
assert.match(bed,/readonly property bool compactPad: bed.sequencerLayout/);
assert.match(bed,/text: bed.capEngraving\(key.installedCap\)/);
console.log("PX2_GROUPED_ROWS_SOURCE_PASS exact note IDs, engraving, compatibility, row formulas and 120-piece custody");
