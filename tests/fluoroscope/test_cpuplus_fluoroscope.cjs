"use strict";
const test=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path");
const root=path.resolve(__dirname,"..","..");
const source=fs.readFileSync(path.join(root,"widgets/cpuplus/CpuPlusFluoroscopePolicy.js"),"utf8");
const p=new Function(source.replace(/^\.pragma library\n/,"")+"\nreturn {plan,percentTrace,traceFrame};")();
const plan=(mode,memory=null,count=null,entry=null,cpu=null,thermal=0,system="ALL",network=null)=>p.plan(mode,memory,count,entry,cpu,thermal,system,network);
test("actual contextual labels without false zeros",()=>{
    assert.equal(plan(0).evidence,false);
    assert.deepEqual(plan(0,null,null,null,{id:"system:cpu",category:"CPU",usage:23.4}),{label:"CPU",value:"23.4%",state:"live",evidence:true,metric:"cpuPercent"});
    assert.equal(plan(1).evidence,false);
    assert.equal(plan(1,null,0).value,"0 SHOWN");
    assert.equal(plan(2,null,null,{}).evidence,false);
    assert.equal(plan(2,null,null,{tempC:44.2}).value,"44.2°C");
    assert.equal(plan(2,null,null,{rpm:0,rpmAvailable:false},null,1).evidence,false);
    assert.equal(plan(2,null,null,{rpm:0,rpmAvailable:true},null,1).value,"0 RPM");
    assert.equal(plan(3,null,null,{category:"GPU",metric:"BUSY N/A"}).evidence,false);
    assert.equal(plan(3,null,null,{category:"GPU",metric:"77% BUSY"}).value,"77% BUSY");
    assert.equal(plan(3,{diagnosticSubject:"MEMORY",scanBadge:"UNAVAILABLE"}).evidence,false);
    assert.equal(plan(3,{diagnosticSubject:"SWAP",scanBadge:"LIVE // 8s"}).value,"LIVE // 8s");
    assert.equal(plan(3,{diagnosticSubject:"MEMORY",scanBadge:"PAUSED"}).state,"stalled");
    assert.equal(plan(3,{diagnosticSubject:"MEMORY",scanBadge:"SCANNING"}).state,"scanning");
    assert.equal(plan(6,null,null,null,null,0,"ALL",{code:"offline",label:"NO LINK"}).value,"NO LINK");
    assert.equal(plan(4).evidence,false);
});
test("strict bounded existing percent history",()=>{
    const row=(value,gapBefore=false,outcome="success")=>({values:{cpuPercent:value},gapBefore,outcome});
    assert.deepEqual(p.percentTrace([], "cpuPercent"),[]);
    assert.deepEqual(p.percentTrace([row(20)], "cpuPercent"),[]);
    assert.deepEqual(p.percentTrace([row(20),row(80,true)], "cpuPercent"),[]);
    assert.deepEqual(p.percentTrace([row(20),row(null)], "cpuPercent"),[]);
    assert.deepEqual(p.percentTrace([row(20),row(80,false,"failure")], "cpuPercent"),[]);
    assert.deepEqual(p.percentTrace([row(20),row(100,true),row(0)], "cpuPercent"),[{x:25,y:30},{x:135,y:57}]);
    assert.equal(p.percentTrace(Array.from({length:100},(_,i)=>row(i)), "cpuPercent").length,64);
    assert.deepEqual(p.percentTrace([row(20),row(80)],"not-owned"),[]);
});
test("first use enables existing recorder only; routes exact existing actions",()=>{
    const cpu=fs.readFileSync(path.join(root,"widgets/CpuPlusW.qml"),"utf8");
    assert.match(cpu,/cpuFluoroscopeHistoryRequested = true;\s*enableCpuFluoroscopeHistory\(\)/);
    assert.match(cpu,/telemetry.configureObservationHistory\(128, 6000\)/);
    assert.match(cpu,/telemetry.monitorSettlement \|\| telemetry.loading/);
    assert.match(cpu,/onRefreshed\(\)[\s\S]*?Qt.callLater\(cpuPlusWindow.enableCpuFluoroscopeHistory\)/);
    assert.match(cpu,/onMonitorSettlementChanged\(\)[\s\S]*?Qt.callLater\(cpuPlusWindow.enableCpuFluoroscopeHistory\)/);
    assert.match(cpu,/onDiagnosticRequested:[\s\S]*?activeMemoryPane.scanDiagnosticsOpen = !cpuPlusWindow.activeMemoryPane.scanDiagnosticsOpen/);
    assert.match(cpu,/onRefreshRequested: cpuPlusWindow.refreshCpuMenu\(\)/);
    assert.doesNotMatch(cpu,/illustrativePreview:/);
});

test("calibrated selected observed thermal, fan and rate traces",()=>{
    const row=(value,atMs,gapBefore=false)=>({outcome:"success",value,atMs,gapBefore});
    const t=p.traceFrame([row(0,1000),row(50,2000),row(100,4000)],"","temperature");
    assert.equal(t.axis,"0–100°C // 3s");
    assert.deepEqual(t.points,[{x:25,y:57},{x:25+110/3,y:43.5},{x:135,y:30}]);
    assert.equal(p.traceFrame([row(-20,1000),row(125,2000)],"","temperature").axis,"-25–125°C // 1s");
    assert.equal(p.traceFrame([row(0,1000),row(2300,2000)],"","fan").upper,2500);
    assert.equal(p.traceFrame([row(0,1000),row(2048,2000)],"","network").axis,"RX+TX 0–2 KiB/s // 1s");
    assert.deepEqual(p.traceFrame([row(10,1000),row(null,2000)],"","temperature").points,[]);
    assert.deepEqual(p.traceFrame([row(10,1000),row(30,2000,true)],"","temperature").points,[]);
    assert.equal(plan(2,null,null,{id:"thermal:fixture",tempC:0,tempAvailable:false}).evidence,false);
});
