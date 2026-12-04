"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const src=fs.readFileSync(path.resolve(__dirname,"../../services/system/SystemTelemetry.qml"),"utf8");
const a=src.indexOf("    function sameObservationValue(");
const z=src.indexOf("    function refresh()",a);
assert.ok(a>=0&&z>a);
function fixture(){
    return new Function(`let thermalRows=[],fanRows=[],systemRows=[];
        `+src.slice(a,z)+`
        return {publish:publishObservationRows,equal:sameObservationValue,
            rows:()=>({thermal:thermalRows,fans:fanRows,system:systemRows})};`)();
}
const copy=value=>JSON.parse(JSON.stringify(value));
const payload={thermal:[{id:"sensor",value:48}],fans:[{id:"fan",rpm:1400}],
    system:[{id:"system:memory",usage:70.12,contributorsObserved:true,
        contributors:[{pid:10,name:"A",killable:true,value:1024},{pid:20,name:"B",killable:false,value:512}]}]};
test("equal fresh JSON keeps all published array identities",()=>{
    const f=fixture(); f.publish(copy(payload)); const first=f.rows();
    f.publish(copy(payload)); const second=f.rows();
    for(const k of Object.keys(first))assert.equal(second[k],first[k]);
});
test("exact changed field publishes only the affected array",()=>{
    const f=fixture(); f.publish(copy(payload)); const first=f.rows();
    const changed=copy(payload); changed.system[0].usage=70.121;
    f.publish(changed);const second=f.rows();
    assert.notEqual(second.system,first.system);
    assert.equal(second.thermal,first.thermal);
    assert.equal(second.fans,first.fans);
});
test("permission, identity, order and demand metadata are never suppressed",()=>{
    for(const mutate of [
        p=>p.system[0].contributors[0].killable=false,
        p=>p.system[0].contributors[0].pid=11,
        p=>p.system[0].contributors.reverse(),
        p=>p.system[0].contributorsObserved=false,
        p=>p.system[0].contributors=[],
        p=>delete p.system[0].contributorsObserved
    ]){
        const f=fixture(); f.publish(copy(payload)); const first=f.rows();
        const changed=copy(payload);mutate(changed);f.publish(changed);
        assert.notEqual(f.rows().system,first.system);
        assert.deepEqual(f.rows().system,changed.system);
    }
});
test("JSON structure equality handles nested values and key order, not array order",()=>{
    const f=fixture();
    assert.equal(f.equal({a:[1,null],b:false},{b:false,a:[1,null]}),true);
    assert.equal(f.equal([1,2],[2,1]),false);
    assert.equal(f.equal({a:null},{a:false}),false);
    assert.equal(f.equal({a:1},{b:1}),false);
    assert.equal(f.equal([],{}),false);
});
test("clearing failed payload preserves empty arrays and existing fresh-observation signals",()=>{
    const f=fixture();f.publish(copy(payload));f.publish({});const empty=f.rows();
    assert.deepEqual(empty,{thermal:[],fans:[],system:[]});
    f.publish({});for(const k of Object.keys(empty))assert.equal(f.rows()[k],empty[k]);
    const handler=src.slice(src.indexOf("    function finishMonitorObservation("));
    assert.match(handler,/systemTelemetry.publishObservationRows\(payload\)/);
    assert.match(handler,/systemTelemetry.publishObservationRows\(\{\}\)/);
    assert.match(handler,/systemTelemetry.loading = false;[\s\S]*?systemTelemetry.refreshed\(\);[\s\S]*?systemTelemetry.monitorObservation\(/);
    assert.equal((handler.match(/systemTelemetry.refreshed\(\)/g)||[]).length,1);
});
