const {test}=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), vm=require("node:vm"), path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const p=vm.createContext({});
vm.runInContext(read("services/tomograph/ActivityHistory.js"),p);
test("bounded deduplicated history; initial states and chronological sequence",()=>{
    const b=p.create();
    assert.equal(p.append(b,"voiceState","IDLE",100),true);
    assert.equal(p.append(b,"voiceState","IDLE",101),false);
    assert.equal(p.append(b,"voiceState","private payload",102),false);
    assert.equal(p.append(b,"unknown",true,102),false);
    assert.equal(p.snapshot(b)[0].initial,true);
    for(let i=0;i<300;i++) assert.equal(p.append(b,"snapshotLoading",i%2===0,200+i),true);
    const rows=p.snapshot(b);
    assert.equal(rows.length,256);
    assert.equal(rows[0].sequence,46);
    assert.equal(rows[255].sequence,301);
    rows[0].value="mutated";
    assert.notEqual(p.snapshot(b)[0].value,"mutated");
});
test("wall clock rollback does not reorder transitions",()=>{
    const b=p.create();
    p.append(b,"voiceState","IDLE",100);
    p.append(b,"voiceState","SPEAKING",50);
    assert.equal(p.snapshot(b)[1].sequence,2);
    assert.equal(p.snapshot(b)[1].atMs,50);
});
test("recorder is independent of menu visibility and launches nothing",()=>{
    const w=read("widgets/TomographW.qml");
    assert.match(w,/onSnapshotLoadingChanged: recordActivity/);
    assert.match(w,/if \(!activityBank \|\| !selfAccounting\) return;/);
    assert.match(w,/accepted=History.append\(activityBank,id,value,startedMs\);/);
    assert.doesNotMatch(w,/Process\s*\{|Timer\s*\{|FileView\s*\{/);
});
