const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const assert=require("node:assert/strict");
const ctx=vm.createContext({assert});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../../services/diagnostics/DiagnosticWidgetLifecycle.js"),"utf8"),ctx);
function verify(assert,P) {
    const ids=P.lifecycleIds();
    assert(ids.length===15&&new Set(ids).size===15,"stable distinct targets");
    assert(P.validSelection(ids)&&P.validSelection(["git"]),"all and individual");
    assert(!P.validSelection([])&&!P.validSelection(["git","git"])&&!P.validSelection(["unknown"]),"invalid selections");
    assert(!P.validSelection(Array(1)),"sparse selection refused");
    assert(!P.lifecycleStart(["git"],{git:false,extra:true},1000,5000),"snapshot extra refused");
    assert(!P.lifecycleStart(["git"],{git:1},1000,5000),"nonboolean refused");
    assert(!P.lifecycleStart(["git"],{git:false},1000,999),"duration bound");
    const initial={git:false,hospital:true};
    const run=P.lifecycleStart(["git","hospital"],initial,1000,5000);
    initial.git=true;
    assert(run.initial.git===false,"snapshot detached");
    assert(!P.lifecycleObserve(run,"forest",true,1100)&&run.events.length===0,"unselected ignored");
    assert(P.lifecycleObserve(run,"git",true,2000),"open");
    assert(P.lifecycleObserve(run,"git",true,2100)&&run.events.length===1,"duplicate ignored");
    assert(P.lifecycleObserve(run,"hospital",false,3000),"close initial open");
    assert(P.lifecycleObserve(run,"git",false,4000),"close");
    assert(P.lifecycleObserve(run,"git",true,5000),"reopen");
    const report=P.lifecycleFinish(run,6000,"COMPLETE");
    assert(report.status==="COMPLETE"&&report.elapsedMs===5000,"exact completion");
    assert(report.stats[0].openMs===3000&&report.stats[0].opens===2&&report.stats[0].closes===1,"open occupancy");
    assert(report.stats[1].openMs===2000&&report.stats[1].opens===0&&report.stats[1].closes===1,"initial-open occupancy");
    assert(report.events.length===4&&report.events[0].atMs===1000,"relative events");
    report.events[0].open=false;
    assert(run.events[0].open===true,"detached report");
    assert(P.lifecycleFinish(run,5500,"CANCELLED").status==="CANCELLED","cancel partial");
    assert(P.lifecycleFinish(run,5500,"COMPLETE").status==="FAILED","early completion refused");
    assert(P.lifecycleFinish(run,6001,"COMPLETE").status==="FAILED","late completion refused");
    assert(P.lifecycleFinish(run,4999,"CANCELLED")===null,"finish before event refused");
    const backwards=P.lifecycleStart(["git"],{git:false},1000,5000);
    P.lifecycleObserve(backwards,"git",true,3000);
    assert(!P.lifecycleObserve(backwards,"git",false,2999)&&P.lifecycleFinish(backwards,6000,"COMPLETE").status==="FAILED","clock rollback");
    const over=P.lifecycleStart(["git"],{git:false},1000,5000);
    for(let i=0;i<512;i++)assert(P.lifecycleObserve(over,"git",i%2===0,1000+i),"bounded event "+i);
    assert(!P.lifecycleObserve(over,"git",true,2000)&&P.lifecycleFinish(over,6000,"COMPLETE").status==="FAILED","overflow fails closed");
    const late=P.lifecycleStart(["git"],{git:false},1000,5000);
    assert(!P.lifecycleObserve(late,"git",true,6001)&&late.fault==="CAPTURE DEADLINE EXCEEDED","late event fails");
    const all=P.lifecycleStart(ids,Object.fromEntries(ids.map(id=>[id,false])),0,1000);
    assert(P.lifecycleFinish(all,1000,"COMPLETE").stats.length===15,"all quiet windows reported");
}

vm.runInContext(verify.toString()+"\nverify(assert,{lifecycleIds,validSelection,lifecycleStart,lifecycleObserve,lifecycleFinish});",ctx);
console.log("universal lifecycle contract PASS");

vm.runInContext(`
    const delayed=lifecycleStart(["git"],{git:false},1000,1000);
    assert(lifecycleFinishObserved(delayed,1999)===null);
    const completed=lifecycleFinishObserved(delayed,2037);
    assert(completed.status==="COMPLETE"&&completed.elapsedMs===1000&&completed.completionDelayMs===37);
    assert(lifecycleFinishObserved(delayed,2251).status==="FAILED");
`,ctx);
const shell=fs.readFileSync(path.join(__dirname,"../../shell.qml"),"utf8");
const adapter=fs.readFileSync(path.join(__dirname,"../../services/diagnostics/DiagnosticWidgetLifecycleAdapter.qml"),"utf8");
// AppControl and Git are built on first open: the lifecycle source is the built window or null.
assert(shell.includes('"appcontrol": appControlHost.window'));assert(adapter.includes('recorder.subscribed("appcontrol")'));
assert(shell.includes('"camera": cameraWindow'));assert(adapter.includes('recorder.subscribed("camera")'));
assert(shell.includes('"hospital": hospitalWindow'));assert(adapter.includes('recorder.subscribed("hospital")'));
assert(shell.includes('"finance": financeWidgetHost.window'));assert(adapter.includes('recorder.subscribed("finance")'));
assert(shell.includes('"git": gitHost.window'));assert(adapter.includes('recorder.subscribed("git")'));
assert(shell.includes('"company-network": companyNetworkWindow'));assert(adapter.includes('recorder.subscribed("company-network")'));
assert(shell.includes('"tasks": tasksWindow'));assert(adapter.includes('recorder.subscribed("tasks")'));
assert(shell.includes('"forest": forestWindow'));assert(adapter.includes('recorder.subscribed("forest")'));
assert(shell.includes('"apollo-hub": apolloHubWindow'));assert(adapter.includes('recorder.subscribed("apollo-hub")'));
assert(shell.includes('"cpuplus": cpuPlusWindow'));assert(adapter.includes('recorder.subscribed("cpuplus")'));
assert(shell.includes('"weather": weatherStationWindow'));assert(adapter.includes('recorder.subscribed("weather")'));
assert(shell.includes('"social": messagingWindow'));assert(adapter.includes('recorder.subscribed("social")'));
assert(shell.includes('"time": timewWindow'));assert(adapter.includes('recorder.subscribed("time")'));
assert(shell.includes('"notifications": notificationsHubWindow'));assert(adapter.includes('recorder.subscribed("notifications")'));
assert(shell.includes('"media": sharedMediaDock'));assert(adapter.includes('recorder.subscribed("media")'));
assert(!/\bProcess\s*\{/.test(adapter));
assert(!/repeat:\s*true/.test(adapter));

vm.runInContext(`
    const timed=lifecycleStart(["appcontrol","git","hospital","media"],{appcontrol:false,git:false,hospital:false,media:false},1000,1000);
    assert(lifecycleTiming(timed,"appcontrol","opening","selection-row","app",7,1020));
    assert(lifecycleTiming(timed,"appcontrol","work","task-rows","cpu-kill",4,1030));
    assert(lifecycleTiming(timed,"git","dock","toggle","",10,1050));
    assert(lifecycleTiming(timed,"git","dock","toggle","",20,1080));
    assert(lifecycleTiming(timed,"hospital","dock","toggle","",2,1085));
    assert(lifecycleTiming(timed,"media","frame","cava-apply","",1,1090));
    assert(!lifecycleTiming(timed,"forest","dock","toggle","",1,1090));
    assert(!lifecycleTiming(timed,"git","dock","private title","",1,1090));
    assert(!lifecycleTiming(timed,"git","dock","toggle","",100,1090));
    assert(!lifecycleTiming(timed,"git","dock","toggle","",1,2001));
    const report=lifecycleFinish(timed,2000,"COMPLETE");
    assert(report.timings.length===5&&report.timingRejected===3);
    const git=report.timings.find(x=>x.id==="git");
    assert(git.count===2&&git.totalMs===30&&git.maxMs===20);
    git.count=99;assert(timed.timings.find(x=>x.id==="git").count===2);
`,ctx);

vm.runInContext(`
    const loopRun=lifecycleStart(["git"],{git:false},1000,1000);
    assert(lifecycleLoopTick(loopRun,100,1100));
    assert(lifecycleLoopTick(loopRun,400,1500));
    assert(!lifecycleLoopTick(loopRun,100,1500));
    const loopReport=lifecycleFinish(loopRun,2000,"COMPLETE");
    assert(loopReport.eventLoop.ticks===2&&loopReport.eventLoop.gapCount===1&&loopReport.eventLoop.gaps[0].fromMs===100);
    const verified={status:"COMPLETE",evidence:{scope:"launching-quickshell"}};
    assert(lifecycleCombined(loopReport,verified,true,false).status==="COMPLETE");
    assert(lifecycleCombined(loopReport,{status:"NOT VERIFIED"},true,false).status==="PARTIAL");
    assert(lifecycleCombined(loopReport,verified,true,true).status==="CANCELLED");
    assert(lifecycleCombined({status:"FAILED"},verified,true,false).status==="FAILED");
    assert(lifecycleCombined(loopReport,null,false,false).status==="COMPLETE");
    assert(lifecycleCombined({...loopReport,eventLoop:{ticks:0}},verified,true,false).status==="PARTIAL");
`,ctx);
assert(shell.includes("resourceCapture: universalResources"));
assert(shell.includes("universalLifecycle.loopTick(elapsed,now)"));
assert(adapter.includes("readonly property bool active: observing || awaitingResource"));

vm.runInContext(`
    const liveLate=lifecycleStart(["git"],{git:false},1000,60000);
    assert(lifecycleObserve(liveLate,"git",true,2000));
    assert(lifecycleLoopTick(liveLate,400,2400));
    assert(lifecycleTiming(liveLate,"git","dock","toggle","",5,2500));
    const lateReport=lifecycleFinishObserved(liveLate,79132);
    assert(lateReport.status==="FAILED"&&lateReport.completionDelayMs===18132);
    assert(lateReport.requestedMs===60000&&lateReport.observedPrefix.elapsedMs===1500);
    assert(lateReport.observedPrefix.events.length===1&&lateReport.observedPrefix.stats[0].openMs===500);
    assert(lateReport.observedPrefix.eventLoop.gapCount===1&&lateReport.observedPrefix.timings.length===1);
    assert(lifecycleCombined(lateReport,{status:"NOT VERIFIED",evidence:null},true,false).status==="FAILED");
    assert(lifecycleCombined(lateReport,{status:"NOT VERIFIED",evidence:null},true,false).observedPrefix.elapsedMs===1500);
`,ctx);
