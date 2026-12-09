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

test("stable event lookup and chronological stepping across physical wrap",()=>{
    const b=p.create();
    assert.equal(p.stepEvent(b,0,1),null);
    for(let i=0;i<260;i++)p.append(b,"snapshotLoading",i%2===0,i);
    assert.equal(p.eventAt(b,4),null);
    assert.equal(p.eventAt(b,5).sequence,5);
    assert.equal(p.eventAt(b,261),null);
    assert.equal(p.stepEvent(b,256,1).sequence,257);
    assert.equal(p.stepEvent(b,257,-1).sequence,256);
    assert.equal(p.stepEvent(b,5,-1),null);
    assert.equal(p.stepEvent(b,260,1),null);
    assert.equal(p.stepEvent(b,0,-1).sequence,260);
    assert.equal(p.stepEvent(b,0,1).sequence,5);
    assert.equal(p.stepEvent(b,4,1),null);
    assert.equal(p.stepEvent(b,10,2),null);
    const copy=p.eventAt(b,10);copy.value="mutated";
    assert.notEqual(p.eventAt(b,10).value,"mutated");
    p.append(b,"snapshotLoading",true,260);
    assert.equal(p.eventAt(b,5),null);
    assert.equal(p.eventAt(b,6).sequence,6);
});

test("service filter retains physical positions and chronological navigation",()=>{
    const b=p.create();
    for(let i=0;i<260;i++)p.append(b,i%2?"voiceBusy":"snapshotLoading",Math.floor(i/2)%2===0,i);
    const all=p.filterSummary(b,"ALL"), voice=p.filterSummary(b,"VOICE");
    assert.equal(all.count,256);
    assert.equal(voice.count,128);
    assert.equal(voice.groups[0],2);
    assert.equal(voice.first,6);
    assert.equal(voice.last,260);
    assert.equal(p.filteredGroup(b,0,"VOICE").sequence,260);
    assert.equal(p.filteredGroup(b,0,"TELEMETRY").sequence,259);
    assert.equal(p.filteredStep(b,256,1,"VOICE").sequence,258);
    assert.equal(p.filteredStep(b,258,-1,"VOICE").sequence,256);
    assert.equal(p.filteredStep(b,0,-1,"MEMORY"),null);
    assert.equal(p.filterSummary(b,"INVALID").count,0);
});

test("timeline preserves chronological domain, wrap and filter",()=>{
    const b=p.create();
    assert.equal(p.timeline(b,"ALL").marks.length,0);
    for(let i=0;i<260;i++)p.append(b,i%2?"voiceBusy":"snapshotLoading",Math.floor(i/2)%2===0,i);
    const all=p.timeline(b,"ALL"),v=p.timeline(b,"VOICE");
    assert.equal(all.first,5);assert.equal(all.last,260);
    assert.equal(all.marks.length,256);
    assert.equal(v.first,5);assert.equal(v.last,260);
    assert.equal(v.marks.length,128);
    assert.equal(v.marks[0].sequence,6);
    assert.equal(p.timelinePick(v,"VOICE",1.5/256,0.001),6);
    assert.equal(p.timelinePick(v,"TELEMETRY",1.5/256,0.1),0);
    assert.equal(p.timelinePick(v,"VOICE",0,0.001),0);
    assert.equal(p.timeline(b,"MEMORY").marks.length,0);
});
