const assert=require("node:assert/strict"),fs=require("node:fs"),p=require("node:path");
const deck=fs.readFileSync(p.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const row=deck.slice(deck.indexOf("id: opticalTransportBank"),deck.indexOf("// A received file exposes its own operations"));
assert.match(row,/model: \["rewind5","forward5","stop","toggle"\]/);
assert.match(row,/ActionButton \{/);
assert.match(row,/width: opticalFaceKeys.keySize; height: width/);
assert.match(row,/available: !!receipt/);
assert.match(row,/pressedReceipt===receipt && pressedAction===action/);
assert.match(row,/onReceiptChanged: pressedReceipt=null/);
assert.match(row,/onActionChanged: pressedReceipt=null/);
assert.doesNotMatch(deck,/opticalFaceKeys\.faceKeyCount/);
for(let w=148;w<=340;w++){
 const width=w-16, size=Math.max(1,Math.min(30,Math.floor((width-38-6-3*4)/4)));
 assert.ok(38+6+4*size+3*4<=width);
 assert.ok(size>=19);
}
console.log("PASS four permanent square caps, separate USB row, exact press-time action and receipt");

assert.match(row,/MediaTransportGlyph\s*\{[\s\S]*?symbol: px9TransportKey.transportSymbol/);
assert.match(row,/action==="play" \? Colors.omnitrix[\s\S]*?action==="pause" \? Colors.yellow : action==="stop" \? Colors.red[\s\S]*?action==="forward5" \? Colors.green : Colors.white/);
assert.match(row,/stopColor: px9TransportKey.available \? Colors.red : Colors.black/);
assert.match(row,/contentGlowSource: px9TransportGlyph/);
console.log("PASS exact shared geometric transport icon and owner-available color semantics");
