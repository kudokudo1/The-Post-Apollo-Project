"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs"),path=require("node:path");
const root=path.resolve(__dirname,"../../services/system");
const read=name=>fs.readFileSync(path.join(root,name),"utf8");
const Ring=new Function(read("CircularHistory.js")+"\nreturn {create,append,snapshot};")();
const api=new Function("Ring",read("SystemObservationHistory.js").replace(/^\.import[^\n]*\n/m,"")+"\nreturn {create,append,snapshot,selectTrend,appendTrend,trendSnapshot};")(Ring);
const observation=(sequence,atMs=sequence*1000,extra={})=>({sequence,atMs,outcome:"success",mode:"WATCH",
    values:{cpuPercent:12,memoryPercent:52,swapPercent:0,rootStoragePercent:55,collectorCpuMs:34,collectorWallMs:194},...extra});
test("reject invalid configuration and nonmonotonic or duplicate observations",()=>{
    for(const capacity of [0,4097,1.5,NaN])assert.throws(()=>api.create(capacity,1500));
    for(const gap of [0,Infinity,NaN])assert.throws(()=>api.create(4,gap));
    const bank=api.create(4,1500);
    assert.equal(api.append(bank,observation(1)),true);
    for(const row of [observation(1,2000),observation(0,2000),observation(2,1000),
        observation(2,999),observation(2,NaN),observation(2,2000,{outcome:"bogus"})])
        assert.equal(api.append(bank,row),false);
    assert.equal(api.snapshot(bank).length,1);
});
test("preserve failures, unavailable metrics, zero and sequence/time gaps",()=>{
    const bank=api.create(8,1500);
    api.append(bank,observation(1));
    api.append(bank,observation(2,2000,{outcome:"timeout",mode:"ALERT"}));
    api.append(bank,observation(4,4000,{mode:"FOCUS",values:{cpuPercent:0,memoryPercent:101,swapPercent:null,collectorCpuMs:NaN}}));
    api.append(bank,observation(5,7000));
    const rows=api.snapshot(bank);
    assert.equal(rows[0].values.swapPercent,0);
    assert.equal(rows[1].outcome,"timeout");
    assert.equal(rows[1].mode,"ALERT");
    assert.equal(rows[1].values.memoryPercent,null);
    assert.equal(rows[1].values.collectorCpuMs,34);
    assert.equal(rows[2].values.cpuPercent,0);
    assert.equal(rows[2].values.memoryPercent,null);
    assert.equal(rows[2].values.swapPercent,null);
    assert.equal(rows[2].values.collectorCpuMs,null);
    assert.deepEqual(rows.map(x=>x.gapBefore),[false,false,true,true]);
});
test("wrap chronological data, preserve spikes and isolate snapshots",()=>{
    const bank=api.create(3,1500);
    for(let n=1;n<=6;n++)api.append(bank,observation(n,n*1000,{values:{memoryPercent:n===5?99:20}}));
    const rows=api.snapshot(bank);
    assert.deepEqual(rows.map(x=>x.sequence),[4,5,6]);
    assert.deepEqual(rows.map(x=>x.values.memoryPercent),[20,99,20]);
    rows[1].values.memoryPercent=0;rows.pop();
    assert.equal(api.snapshot(bank)[1].values.memoryPercent,99);
    assert.equal(api.snapshot(bank).length,3);
});
test("one million events retain only fixed scalar slots, no external payload",()=>{
    const bank=api.create(64,1500);
    const slots=Object.values(bank.rings).map(r=>r.slots);
    for(let n=1;n<=1000000;n++){
        const row=observation(n);
        row.values.arbitrary="untrusted payload";row.args="not retained";row.mode="unknown";
        api.append(bank,row);
    }
    const rings=Object.values(bank.rings);
    assert.equal(rings.length,11);
    rings.forEach((r,i)=>{assert.equal(r.slots,slots[i]);assert.equal(r.slots.length,64);assert.equal(r.size,64);});
    assert.equal(api.snapshot(bank)[0].sequence,999937);
    assert.equal(api.snapshot(bank).at(-1).sequence,1000000);
    assert.equal(api.snapshot(bank)[0].mode,null);
    assert.ok(!JSON.stringify(bank).includes("untrusted payload"));
    assert.ok(!JSON.stringify(bank).includes("not retained"));
});

test("selected device history admits only exact verified measurements, bounded lifetime",()=>{
    const b=api.create(3,1500);
    assert.equal(api.selectTrend(b,"temperature","thermal:fixture"),true);
    for(let i=1;i<=5;i++){
        api.append(b,observation(i));
        api.appendTrend(b,{thermal:[{id:"thermal:fixture",tempC:i,tempAvailable:i!==4},{id:"thermal:other",tempC:80,tempAvailable:true}]});
    }
    assert.deepEqual(api.trendSnapshot(b,"temperature","thermal:fixture").map(x=>x.value),[3,null,5]);
    assert.deepEqual(api.trendSnapshot(b,"temperature","thermal:other"),[]);
    assert.equal(api.selectTrend(b,"network","system:net:fixture"),true);
    api.append(b,observation(6));
    api.appendTrend(b,{system:[{id:"system:net:fixture",traceRxBps:40,traceTxBps:2}]});
    assert.equal(api.trendSnapshot(b,"network","system:net:fixture")[0].value,42);
    assert.deepEqual(api.trendSnapshot(b,"temperature","thermal:fixture"),[]);
    assert.equal(api.selectTrend(b,"",""),true);
    assert.equal(b.trend,null);
});
