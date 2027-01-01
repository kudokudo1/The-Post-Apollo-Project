"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const path=require("node:path");
const src=fs.readFileSync(path.resolve(__dirname,"../../services/system/SystemTelemetry.qml"),"utf8");
const a=src.indexOf("    function refresh()");
const z=src.indexOf("    // One-shot deadline",a);
assert.ok(a>=0&&z>a);
function fixture(){
    return new Function(`let monitorSettlement=null,loading=false,errorText="",thermalRows=[],fanRows=[],systemRows=[];
    let launches=0,outcomes=[],refreshes=0,detailPublishedAttempt=0;
    let cpuDetailRequest=null,cpuDetailSample=null,cpuDetailEpoch=0,cpuDetailSampleAt=0;
    const monitorProcess={running:false,exec(){launches++;this.running=true;}};
    const contributorDemand=[], observationHistoryBank=null;
    function monitorScript(){return "fixture";}
    const accountingLifetime="fixture";
    const acquisitionAccounting={attempts:0,successful:0,failed:0,expired:0,timed:0,totalMs:0,maxMs:null,lastMs:null,clockRejects:0};
    const systemTelemetry={
        acquisitionAccounting,
        get detailPublishedAttempt(){ return detailPublishedAttempt; },
        set detailPublishedAttempt(serial){ detailPublishedAttempt=serial; },
        accountMonitorOutcome,publishCpuDetail,
        get errorText(){return errorText;},set errorText(v){errorText=v;},
        get loading(){return loading;},set loading(v){loading=v;},
        traceSubprocessLag(){},publishObservationRows(p){thermalRows=p.thermal||[];fanRows=p.fans||[];systemRows=p.system||[];},
        recordHistoryOutcome(){},refreshed(){refreshes++;},monitorObservation(ok){outcomes.push(ok);}
    };
    `+src.slice(src.indexOf("    function publishCpuDetail("),src.indexOf("    // Bounded optional session recorder"))+src.slice(src.indexOf("    function accountMonitorOutcome("),src.indexOf("    property var monitorSettlement"))+src.slice(a,z)+`
    return {refresh,event:acceptMonitorEvent,expire:expireMonitor,worker:monitorProcess,
        accounting:readAcquisitionAccounting,
        state:()=>({monitorSettlement,loading,errorText,launches,outcomes:[...outcomes],refreshes,systemRows,detailPublishedAttempt})};`)();
}
const valid=JSON.stringify({thermal:[],fans:[],system:[{id:"system:cpu"},{id:"system:memory"}],error:""});
const events={stdout:["stdout",valid,0],stderr:["stderr","",0],exit:["exit",0,0]};
for(const order of [["stdout","stderr","exit"],["stdout","exit","stderr"],["stderr","stdout","exit"],["stderr","exit","stdout"],["exit","stdout","stderr"],["exit","stderr","stdout"]]){
    test("settles exactly once: "+order.join(","),()=>{
        const f=fixture();f.refresh();
        for(const e of order.slice(0,2)){
            f.event(...events[e]);f.refresh();
            assert.equal(f.state().launches,1);
            assert.equal(f.state().loading,true);
            assert.deepEqual(f.state().outcomes,[]);
            assert.equal(f.state().detailPublishedAttempt,0);
        }
        f.worker.running=false;f.event(...events[order[2]]);
        assert.deepEqual(f.state().outcomes,[true]);assert.equal(f.state().refreshes,1);
        assert.equal(f.state().monitorSettlement,null);
        assert.equal(f.state().detailPublishedAttempt,1);
        assert.equal(f.accounting().attempts,1);assert.equal(f.accounting().successful,1);assert.equal(f.accounting().timed,1);
        f.event(...events[order[2]]);assert.deepEqual(f.state().outcomes,[true]);
        f.refresh();assert.equal(f.state().launches,2);
        assert.equal(f.state().detailPublishedAttempt,1,"new launch does not publish");
    });
}
test("invalid payload, nonzero exit, abnormal exit and stderr never succeed",()=>{
    for(const [output,stderr,code,status] of [["{}","",0,0],["","",0,0],[valid,"warning",0,0],[valid,"",1,0],[valid,"",0,1]]){
        const f=fixture();f.refresh();f.event("stdout",output,0);f.event("stderr",stderr,0);
        f.worker.running=false;f.event("exit",code,status);
        assert.deepEqual(f.state().outcomes,[false]);assert.equal(f.state().refreshes,1);
        assert.deepEqual(f.state().systemRows,[]);assert.ok(f.state().errorText);
        assert.equal(f.state().detailPublishedAttempt,0);
        assert.equal(f.accounting().failed,1);assert.equal(f.accounting().successful,0);
    }
});
test("timeout reports once, rejects late success, blocks reuse until custody settled",()=>{
    const f=fixture();f.refresh();f.event(...events.stdout);f.expire();f.expire();
    assert.deepEqual(f.state().outcomes,[false]);assert.equal(f.state().loading,false);
    assert.equal(f.worker.running,false);f.refresh();assert.equal(f.state().launches,1);
    f.event(...events.exit);f.refresh();assert.equal(f.state().launches,1);
    f.event(...events.stderr);assert.equal(f.state().monitorSettlement,null);
    assert.deepEqual(f.state().outcomes,[false]);assert.deepEqual(f.state().systemRows,[]);
    assert.equal(f.state().detailPublishedAttempt,0);
    assert.equal(f.accounting().expired,1);assert.equal(f.accounting().successful,0);assert.equal(f.accounting().timed,1);
    f.refresh();assert.equal(f.state().launches,2);
});
