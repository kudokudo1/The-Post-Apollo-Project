const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),vm=require("node:vm"),path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const p=vm.createContext({});vm.runInContext(read("services/tomograph/ActivityHistory.js"),p);
test("physical group selection survives wrap",()=>{
    const b=p.create();
    assert.equal(p.groupEvent(b,0),null);
    for(let i=0;i<260;i++)p.append(b,"snapshotLoading",i%2===0,i);
    assert.equal(b.size,256);
    assert.equal(p.groupEvent(b,0).sequence,260);
    assert.equal(p.groupEvent(b,63).sequence,256);
    assert.equal(p.groupEvent(b,64),null);
});
test("dial is demand-loaded and reuses existing chassis",()=>{
    const d=read("widgets/TomographActivityDial.qml"),w=read("widgets/TomographW.qml");
    assert.match(d,/InstrumentChassis\s*\{/);
    assert.match(d,/sequence % 256/);
    assert.match(w,/active: root.menuOpen && root.historyView/);
    assert.doesNotMatch(d,/Timer\s*\{|Process\s*\{/);
});
