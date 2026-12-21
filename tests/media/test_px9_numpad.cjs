const assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), p=require("node:path");
const root=p.join(__dirname,"../.."), read=f=>fs.readFileSync(p.join(root,f),"utf8");
const m=vm.runInNewContext(read("components/Px9NumericEntry.js")+"\n({keys,press,value,envelope})");
assert.deepEqual(Array.from(m.keys),["7","8","9","4","5","6","1","2","3","","0","C"]);
assert.equal(m.press("01","2"),"012"); assert.equal(m.press("012","4"),"012");
assert.equal(m.press("123","C"),""); assert.equal(m.press("12","T"),"12");
assert.equal(m.value("012"),12); assert.equal(m.value("0"),null);
const q=read("components/MediaDeckOpticalNumpad.qml");
const actions=q.slice(q.indexOf("    function input("),q.indexOf("    component Cap"));
for (const available of [false,true]) {
    const c={Entry:m,digits:"",feedback:"",cueAvailable:available,results:[]};
    c.cueRequested=(index)=>c.results.push(index);
    vm.createContext(c); vm.runInContext(actions,c);
    c.input("4"); c.input("2"); assert.deepEqual(c.results,[]);
    c.submit(); assert.deepEqual(c.results,available?[42]:[]);
    if(!available) assert.equal(c.feedback,"NO NUMBERED CUE SOURCE");
    c.input("C"); c.submit(); assert.equal(c.feedback,"ENTER A NUMBER");
}
assert.doesNotMatch(actions,/\b(?:play|seek|load)\s*\(/);
console.log("PASS PX-9 key order, bounded numeric entry/clear, exact declared cue gate and no transport");

// Reserve the largest supported 152.4mm disc in every form. Measure
// the same horizontal layout formula used by the production spindle.
function fixedLane(chassisWidth, chassisHeight) {
    const d=Math.floor(Math.min(195,chassisWidth*.675,chassisHeight-30-34));
    const center=Math.max(chassisWidth*.64,Math.min(chassisWidth*.69,chassisWidth-Math.max(4,chassisWidth*.03)-d/2));
    return m.envelope(13,44,center,d*1.27,chassisHeight-36);
}
assert.equal(fixedLane(198,240).width,23);
assert.equal(fixedLane(289,260).width,42);
assert.equal(fixedLane(289,260).fits,false);
assert.equal(fixedLane(310,260).fits,true);
console.log("PASS fixed largest-media keepout: 23px compact, 42px standard, wider chassis fit");
