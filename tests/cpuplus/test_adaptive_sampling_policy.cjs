"use strict";
const test=require("node:test");
const assert=require("node:assert/strict");
const fs=require("node:fs");
const vm=require("node:vm");
const path=require("node:path");
const source=fs.readFileSync(path.resolve(__dirname,"../../services/system/AdaptiveSamplingPolicy.js"),"utf8");
const p=vm.createContext({});
vm.runInContext(source.replace(/^\.pragma library\s*/,""),p);
// Synthetic values only, never production defaults.
const c={baselineMs:1000,focusMs:500,alertMs:250,raiseAt:85,recoverBelow:70,
    raiseDwellMs:2000,recoverDwellMs:3000,minStateMs:1000,maxGapMs:1500};
function rig(config=c){
    let s=p.initial();
    return {step(now,value,demand=false,budget=true,at=now){
        s=p.transition(s,{nowMs:now,detailDemand:demand,budgetAllowsDetail:budget,
            observation:value===undefined?null:{atMs:at,value}},config);
        assert.ok(s);return s;
    },state:()=>s,interval:()=>p.requestedInterval(s,config)};
}
test("invalid or absent budget/configuration cannot enable escalation",()=>{
    assert.equal(p.validConfig(null),false);
    assert.equal(p.validConfig({...c,alertMs:0}),false);
    assert.equal(p.validConfig({...c,recoverBelow:90}),false);
    assert.equal(p.transition(p.initial(),{nowMs:0},null),null);
    const s=p.transition(p.initial(),{nowMs:1000,detailDemand:true},c);
    assert.equal(s.mode,"WATCH");assert.equal(s.reason,"budget");
});
test("sustained anomaly raises cadence, hysteresis and sustained recovery lower it",()=>{
    const r=rig();
    assert.equal(r.step(0,86).mode,"WATCH");
    assert.equal(r.step(1000,88).mode,"WATCH");
    assert.equal(r.step(2000,89).mode,"ALERT");
    assert.equal(r.interval(),250);
    assert.equal(r.step(3000,80).mode,"ALERT");
    for(const t of [4000,5000,6000])assert.equal(r.step(t,69).mode,"ALERT");
    assert.equal(r.step(7000,69).mode,"WATCH");
    assert.equal(r.interval(),1000);
});
test("rapid demand toggling does not change state before minimum dwell",()=>{
    const r=rig();r.step(0,20);
    for(let t=1;t<1000;t++)assert.equal(r.step(t,undefined,t%2===1).mode,"WATCH");
    assert.equal(r.step(1000,20,true).mode,"FOCUS");
    assert.equal(r.interval(),500);
    for(let t=1001;t<2000;t++)assert.equal(r.step(t,undefined,t%2===1).mode,"FOCUS");
    assert.equal(r.step(2000,20,false).mode,"WATCH");
});
test("duplicates, stale, unknown and gap observations cannot manufacture dwell or recovery",()=>{
    const r=rig();r.step(0,90);
    assert.equal(r.step(1000,90,false,true,0).mode,"WATCH");
    assert.equal(r.step(2000,90,false,true,0).mode,"WATCH");
    assert.equal(r.step(3000,90).mode,"WATCH");
    r.step(4000,90);assert.equal(r.step(5000,90).mode,"ALERT");
    r.step(6000,60);r.step(7000,null);r.step(8000,60);
    assert.equal(r.step(9000,60,false,true,8000).mode,"ALERT");
    assert.equal(r.step(11000,60).mode,"ALERT");
    assert.equal(p.transition(r.state(),{nowMs:100},c),null);
});
test("budget veto immediately sheds optional detail and limits re-escalation",()=>{
    const r=rig();r.step(0,25);r.step(1000,25,true);
    assert.equal(r.step(1001,25,true,false).mode,"WATCH");
    assert.equal(r.step(1002,25,true,true).mode,"WATCH");
    assert.equal(r.step(2001,25,true,true).mode,"FOCUS");
});
test("bounded state under repeated events; no history or payload growth",()=>{
    const r=rig();r.step(0,20);
    const count=Object.keys(r.state()).length;
    for(let t=1;t<=100000;t++)r.step(t,t%100===0?90:undefined,t%2===0);
    assert.equal(Object.keys(r.state()).length,count);
    assert.ok(JSON.stringify(r.state()).length<400);
    assert.ok([250,500,1000].includes(r.interval()));
});
