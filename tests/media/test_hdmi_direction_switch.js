const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const dir=path.resolve(__dirname,"../../widgets");
const get=name=>fs.readFileSync(path.join(dir,name),"utf8");
const load=name=>{const x=vm.createContext({});vm.runInContext(get(name).replace(/^\.pragma library\n/,""),x);return x};
const D=load("MediaDeckHdmiDirection.js");
const C=load("MediaDeckCordGeometry.js");
// Older Qt QML JavaScript engines lack Array.prototype.flatMap.
vm.runInContext("Array.prototype.flatMap = undefined", C);
const tx={role:"out"}, rx={role:"in"}, neutral={role:""};
assert.equal(D.firstMode("","","",false),"in");
assert.equal(D.firstMode("","","",true),"out");
assert.equal(D.firstMode("","in","",false),"out");
assert.equal(D.firstMode("","","out",false),"out");
assert.equal(D.firstMode("out","out","",false),"out","explicit choice is never reinterpreted");
for(const role of ["in","out"]) {
    assert.equal(D.admits(tx,null,true,role,"","",false),role==="in");
    assert.equal(D.admits(rx,null,true,role,"","",false),role==="out");
    assert.equal(D.admits(tx,null,false,role,"","",false),role==="out");
    assert.equal(D.admits(rx,null,false,role,"","",false),role==="in");
    assert.equal(D.admits(neutral,null,true,role,"","",false),true);
}
for (const a of ["in","out","", "control"]) for(const b of ["in","out","","control"])
    assert.equal(D.fixedConflict(a,b),a===b && (a==="in" || a==="out"));
for (const mode of ["in","out"]) for(const role of ["in","out","","control"]) for(const first of [true,false])
    assert.equal(D.rejectsMode(role,first,mode),(role==="in"||role==="out") && role!==(first?D.opposite(mode):mode));
assert.equal(D.admits(tx,tx,true,"","",tx.role,false),false);
assert.equal(D.admits(rx,rx,false,"",rx.role,"",false),false);
assert.ok(D.admits(tx,rx,false,"",rx.role,"",true),"stock bottom receiver still accepts PX-9 output");
function route(n,y=44) {
    const make=x=>({x,y});
    return {a:make(0),c0:make(n/6),c1:make(n/3),mid:make(n/2),
        c2:make(2*n/3),c3:make(5*n/6),b:make(n)};
}
for(const n of [44,60,120,220]) {
    const m=C.inlineMount(route(n),44,40,24);
    assert.ok(Math.abs(m.x-Math.min(44,Math.max(n/2,n-24)))<1e-7);
    assert.ok(m.x<=n-22);
}
const first=route(60), second=route(60);
for (const key of Object.keys(second)) second[key].x += 60;
const compound=C.inlineMount([first,second],90,40,12);
assert.ok(compound && Math.abs(compound.x-90)<1e-7, "inline switch spans multiple rope segments without flatMap");
const a=C.inlineMount(route(11),44,12,18);
assert.equal(a,null);
const short=C.inlineMount(route(28),44,12,18);
assert.equal(short.x,14);
const moved=C.inlineMount(route(28,71),44,12,18);
assert.equal(moved.y-short.y,27);
const lead=get("MediaDeckApolloSongCord.qml"), rock=get("MediaDeckInlineMode.qml");
assert.match(lead,/route: lead\.nativeWeld\?\.rest \?\? lead\.selectorPaintRoute\s*exposed: lead\.channelExposed && lead\.paintHeads && a\.paintHead && b\.paintHead\s*dragging: !!lead\.captured/);
assert.match(rock,/canPick: visible && !dragging && \(adapterManaged && adapterHolding/);
assert.match(rock,/\? adapterChangeAllowed : \(adapterInstalled && interactive \|\| adapterChangeAllowed\)/);
assert.match(lead,/canReturnInlineAdapter: adapterRegistered && inlineSwitchInteractive[\s\S]*?&& !\(a.hasClaim && b.hasClaim\)/);
assert.match(rock,/pointerBounds: canPick\s*\?/);
assert.match(get("MediaDeckHdmiLead.qml"),/inlineSwitchInteractive: !Direction\.known\(aRole\) && !Direction\.known\(bRole\)\s*&& !\(endpointA\?\.hasClaim && endpointB\?\.hasClaim\)/);
console.log("PASS HDMI A/B direction, legacy typed fits, moved/short shared cable selector and drag input guard");
