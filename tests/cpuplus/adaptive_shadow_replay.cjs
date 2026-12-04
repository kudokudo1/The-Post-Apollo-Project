"use strict";
const fs=require("node:fs");
const path=require("node:path");
const vm=require("node:vm");
const assert=require("node:assert/strict");
const p=vm.createContext({});
vm.runInContext(fs.readFileSync(path.resolve(__dirname,"../../services/system/AdaptiveSamplingPolicy.js"),"utf8").replace(/^\.pragma library\s*/,""),p);
const samples=JSON.parse(fs.readFileSync(0,"utf8"));
assert.equal(samples.length,9);
// Test-only settings: recommendations are never used to schedule work.
const config={baselineMs:2000,focusMs:1000,alertMs:500,raiseAt:85,recoverBelow:70,
    raiseDwellMs:2000,recoverDwellMs:3000,minStateMs:1000,maxGapMs:2000};
const testBudget={cpuMs:100,wallMs:1000};
let state=p.initial();
const decisions=[];
for(const row of samples){
    assert.ok(Number.isFinite(row.cpuMs)&&row.cpuMs>=0);
    assert.ok(Number.isFinite(row.wallMs)&&row.wallMs>0);
    const budget=row.cpuMs<=testBudget.cpuMs&&row.wallMs<=testBudget.wallMs;
    state=p.transition(state,{nowMs:row.atMs,detailDemand:row.mode!=="SUMMARY",
        budgetAllowsDetail:budget,observation:{atMs:row.atMs,value:row.memoryPercent}},config);
    assert.ok(state);
    if(!budget)assert.equal(state.mode,"WATCH");
    const interval=p.requestedInterval(state,config);
    assert.ok([2000,1000,500].includes(interval));
    decisions.push({inputMode:row.mode,recommendedMode:state.mode,reason:state.reason,
        hypotheticalIntervalMs:interval,testBudgetAllowsDetail:budget});
}
process.stdout.write(JSON.stringify(decisions));
