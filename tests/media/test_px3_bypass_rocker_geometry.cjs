const fs=require("node:fs"), assert=require("node:assert/strict"), path=require("node:path");
const qml=fs.readFileSync(path.join(__dirname,"../../widgets/MediaDeckW.qml"),"utf8");
const data=(p)=>Number(qml.match(new RegExp("property int "+p+": (\\d+)"))[1]);
const rocker=data("sideRockerHeight"), outward=data("sideRockerMaxOutset"), underlap=data("sideRockerUnderlap");
assert.equal(rocker,36); assert.equal(outward+underlap,19);
assert.match(qml,/contextSwitchBypassHeight: sideRockerHeight/);
assert.match(qml,/width: deck.mixerTabOverhang \+ deck.sideRockerUnderlap\s*height: deck.sideRockerHeight/);
assert.match(qml,/trayPictureBypass.enabled \? deck.contextSwitchBypassOutset/);
assert.match(qml,/item === trayPictureBypass \? deck.contextSwitchBypassOutset/);
assert.match(qml,/const p = contextTrayOpener.visible/);
function row(H,bypass) {
  const inset=13,gap=5;
  const reserved=Math.max(38,Math.min(76,H-2*inset-5*gap-bypass-4*22));
  const cap=Math.floor(42*Math.max(0,Math.min(1,(H-2*inset-5*gap-bypass-reserved)/168)));
  const rockerTop=H-inset-bypass, modules=rockerTop-gap-(3*cap+2*gap);
  const mastEnd=modules-gap, mastStart=Math.max(inset+cap+gap,mastEnd-141);
  return {cap,mastStart,mastEnd,modules,rockerTop,
      mouth:(mastStart+mastEnd)/2+24*Math.min(88/40,(mastEnd-mastStart)/64)};
}
for(const height of [240,260,289,360,417]) {
  const old=row(height,24), next=row(height,rocker);
  assert.ok(next.cap>=22);
  assert.ok(next.mastEnd<=next.modules-5);
  assert.ok(next.mastEnd-next.mastStart>=38);
  assert.ok(next.mouth<old.mouth);
  assert.ok(next.rockerTop+rocker<=height-13);
}
console.log("PASS equal 36px PX-3/PX-6 rocker and real antenna/socket corridor at five tray heights");
