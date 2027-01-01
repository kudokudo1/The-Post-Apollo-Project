"use strict";
const test=require("node:test"),assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path");
const root=path.resolve(__dirname,"../../services/system");
const read=name=>fs.readFileSync(path.join(root,name),"utf8");
const Ring=new Function(read("CircularHistory.js")+"\nreturn {create,append,snapshot};")();
const History=new Function("Ring",read("SystemObservationHistory.js").replace(/^\.import[^\n]*\n/m,"")+"\nreturn {create,append,snapshot};")(Ring);
const src=read("SystemTelemetry.qml");
const a=src.indexOf("    function configureObservationHistory("),z=src.indexOf("    // Fixed-size owner-local counters",a);
assert.ok(a>=0&&z>a);
function fixture(){
    return new Function("ObservationHistory",`let observationHistoryBank=null,observationHistorySequence=0,observationHistoryUnrecorded=0,
      observationHistoryFailures=0,observationHistoryTimeouts=0,monitorSettlement=null;
      const monitorProcess={running:false};
      `+src.slice(a,z)+`
      return {configure:configureObservationHistory,disable:disableObservationHistory,record:recordHistoryOutcome,read:readObservationHistory,
      busy:v=>monitorSettlement=v,counts:()=>[observationHistorySequence,observationHistoryUnrecorded,observationHistoryFailures,observationHistoryTimeouts]};`)(History);
}
function payload(atMs,memory=52){
    return {system:[{id:"system:cpu",usage:7},{id:"system:memory",usage:memory},{id:"system:swap",usage:0}],
        history:{clock:"monotonic",atMs,collectorCpuMs:35,collectorWallMs:195}};
}
test("disabled default does not retain observations; explicit bounded configuration",()=>{
    const f=fixture();f.record(payload(1000),"success");
    assert.deepEqual(f.read(),[]);assert.deepEqual(f.counts(),[0,0,0,0]);
    assert.equal(f.configure(3,1500),true);assert.equal(f.configure(4,1500),false);
    f.record(payload(1000),"success");
    const row=f.read()[0];assert.equal(row.values.memoryPercent,52);assert.equal(row.values.swapPercent,0);
    assert.equal(row.values.rootStoragePercent,null);assert.equal(row.mode,null);
    f.busy({});assert.equal(f.disable(),false);f.busy(null);
    assert.equal(f.disable(),true);assert.deepEqual(f.read(),[]);
});
test("failures and timeouts count exactly once per input and leave a visible gap",()=>{
    const f=fixture();f.configure(4,1500);
    f.record(payload(1000),"success");
    f.record(null,"failure");f.record(null,"timeout");
    f.record(payload(2000),"success");
    assert.deepEqual(f.counts(),[4,2,1,1]);
    assert.deepEqual(f.read().map(r=>r.sequence),[1,4]);
    assert.equal(f.read()[1].gapBefore,true);
});
test("missing, wrong clock and reversed timestamps do not fabricate observations",()=>{
    const f=fixture();f.configure(3,1500);f.record(payload(1000),"success");
    f.record({system:[]},"success");
    const bad=payload(2000);bad.history.clock="wall";
    f.record(bad,"success");f.record(payload(500),"success");
    assert.deepEqual(f.counts(),[4,3,0,0]);
    assert.equal(f.read().length,1);
});
test("history adds no polling; one shared periodic clock and one deadline",()=>{
    assert.equal((src.match(/systemTelemetry.recordHistoryOutcome\(/g)||[]).length,2);
    assert.match(src,/systemTelemetry.recordHistoryOutcome\(null, "timeout"\)/);
    assert.match(src,/observationHistoryBank \? "history" : ""/);
    assert.match(src,/property var observationHistoryBank: null/);
    assert.equal((src.match(/^    Timer \{/gm)||[]).length,2);
    assert.match(src,/id: monitorPeriodicTimer[\s\S]*?running: systemTelemetry\.periodicIntervalMs > 0[\s\S]*?onTriggered: systemTelemetry\.refresh\(\)/);
    assert.match(src,/id: monitorDeadline[\s\S]*?repeat: false[\s\S]*?running: systemTelemetry\.loading/);
});
