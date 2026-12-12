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

test("time projection preserves separate channels and unknown intervals",()=>{
    const b=p.create();
    p.append(b,"soundBusy",false,1000);
    p.append(b,"soundBusy",true,2000);
    p.append(b,"soundLoaded",true,2500);
    const m=p.timeHistory(b,"SOUND",4000,4000);
    assert.equal(m.start,0);
    assert.equal(m.end,4000);
    assert.equal(m.tracks.length,2);
    assert.equal(m.tracks[0].segments[0].from,1000);
    assert.equal(m.tracks[0].segments[0].to,2000);
    assert.equal(m.tracks[0].segments[1].to,4000);
    assert.equal(m.tracks[1].segments[0].from,2500);
    assert.equal(p.timePick(m,"soundBusy",0.5,0.01),2);
    assert.equal(p.timePick(m,"soundLoaded",0.5,0.01),0);
    const later=p.timeHistory(b,"SOUND",10000,1000);
    assert.equal(later.marks.length,0);
    assert.equal(later.tracks[0].segments[0].from,9000);
    assert.equal(later.tracks[0].segments[0].to,10000);
    const empty=p.timeHistory(b,"CONNECT",4000,4000);
    assert.equal(p.timeTracks(empty)[0].segments.length,0);
    assert.equal(p.timeTracks(empty)[0].lane,"CONNECT");
});
test("clock reversal prevents projecting old epoch into new history",()=>{
    const b=p.create();
    p.append(b,"soundBusy",true,1000);
    p.append(b,"soundLoaded",true,3000);
    p.append(b,"soundBusy",false,1500);
    const m=p.timeHistory(b,"SOUND",4000,4000);
    assert.equal(m.clockDiscontinuity,true);
    assert.equal(m.marks.length,1);
    assert.equal(m.marks[0].sequence,3);
    assert.equal(m.tracks[0].segments[0].from,1500);
});
test("time view is demand loaded and its clock does not sample owners",()=>{
    const w=read("widgets/TomographW.qml"),t=read("widgets/TomographActivityTimeline.qml");
    assert.match(w,/active: root.timelineView/);
    assert.match(w,/bank: root.activityBank/);
    assert.match(t,/running: root.visible/);
    assert.match(t,/History.timeHistory\(bank,filter,Date.now\(\),windowMs\)/);
    assert.doesNotMatch(t,/Process\s*\{|FileView\s*\{|Quickshell.Io/);
});

test("graph identities are independent of report arrivals and display clock",()=>{
    const b=p.create(), ids=Array.from(p.channelIds("ALL"));
    assert.equal(ids.length,33);
    assert.equal(new Set(ids).size,33);
    assert.deepEqual(Array.from(p.channelIds("SOUND")),["soundBusy","soundLoaded"]);
    assert.equal(p.graphTrack(p.timeHistory(b,"SOUND",5000,5000),"soundLoaded").segments.length,0);
    p.append(b,"soundLoaded",true,1000);
    assert.deepEqual(Array.from(p.channelIds("ALL")),ids);
    const t=read("widgets/TomographActivityTimeline.qml");
    assert.match(t,/model: root.displayedChannels/);
    assert.match(t,/channelIds: History.channelIds\(filter\)/);
    assert.doesNotMatch(t,/model: root.tracks/);
    const shared=read("widgets/appcontrol/ProcessMiniGraph.qml");
    assert.match(t,/ProcessMiniGraph\s*\{/);
    assert.match(shared,/TracePaint.drawSegments/);
    assert.match(shared,/renderStrategy: Canvas.Immediate/);
});
test("time graph uses explicit step points and never fills unknown gaps",()=>{
    const b=p.create();
    p.append(b,"soundBusy",false,1000);
    p.append(b,"soundBusy",true,2000);
    const m=p.timeHistory(b,"SOUND",4000,4000);
    const runs=p.graphRuns(p.graphTrack(m,"soundBusy"),0,4000,100,30);
    assert.equal(runs[0].points[0].x,25);
    assert.equal(runs[0].points[0].y,26);
    assert.equal(runs[1].points[0].x,50);
    assert.equal(runs[1].points[0].y,26);
    assert.equal(runs[1].points[1].x,50);
    assert.equal(runs[1].points[1].y,4);
    assert.equal(runs[1].points[2].x,100);
    assert.equal(p.graphRuns(p.graphTrack(m,"soundLoaded"),0,4000,100,30).length,0);
    const n=p.create();
    p.append(n,"connectionsPublicSources",2,1000);
    p.append(n,"connectionsPublicSources",4,2000);
    const v=p.timeHistory(n,"CONNECT",4000,4000);
    const numeric=p.graphRuns(p.graphTrack(v,"connectionsPublicSources"),0,4000,100,30);
    assert.equal(numeric[0].points[0].y,15);
    assert.equal(numeric[1].points[1].y,4);
});

test("stationary and unknown tracks do not request new paint frames on each tick",()=>{
    const b=p.create();
    p.append(b,"soundBusy",true,1000);
    const frame=(now,id)=>p.paintFrame(p.timeHistory(b,"SOUND",now,1000),id,100,46,0);
    assert.equal(frame(3000,"soundBusy"),frame(4000,"soundBusy"));
    assert.equal(frame(3000,"soundLoaded"),frame(4000,"soundLoaded"));
    assert.notEqual(frame(1500,"soundBusy"),frame(1600,"soundBusy"));
    p.append(b,"soundBusy",false,4100);
    assert.notEqual(frame(4100,"soundBusy"),frame(4000,"soundBusy"));
    const t=read("widgets/TomographActivityTimeline.qml");
    const shared=read("widgets/appcontrol/ProcessMiniGraph.qml");
    assert.match(shared,/onExplicitPaintFrameChanged\(\)/);
    assert.match(t,/explicitPaintFrame: \{[\s\S]*?History\.paintFrame/);
    assert.doesNotMatch(t,/onModelChanged\(\)|onChannelChanged\(\)/);
    assert.match(shared,/JSON.parse\(root.geometry.segmentTimeFrame\(root.explicitPaintFrame,root.width,root.historyLimit\)\)/);
});

test("shared graph explicit mode preserves the default process graph contract",()=>{
    const t=read("widgets/TomographActivityTimeline.qml"),g=read("widgets/appcontrol/ProcessMiniGraph.qml");
    assert.match(t,/explicitTimeMode: true/);
    assert.match(t,/RectangularShadow\s*\{/);
    assert.doesNotMatch(t,/Canvas\s*\{/);
    assert.match(g,/property bool explicitTimeMode: false/);
    assert.match(g,/if \(!graphReady \|\| explicitTimeMode\) return/);
    assert.match(g,/root.drawNormalTrace\(ctx,run.points/);
    assert.match(g,/root.drawNormalTrace\(ctx, root.graphPoints/);
    assert.match(g,/model: root.explicitTimeMode \? Math.ceil/);
});

test("Tomograph graph shadow has its required QML import",()=>{
    const t=read("widgets/TomographActivityTimeline.qml");
    assert.match(t,/^import QtQuick\.Effects\s*$/m);
    assert.match(t,/RectangularShadow\s*\{/);
});

test("explicit time segments use the same slot pitch as sampled graphs",()=>{
    const g=read("services/system/GraphHistory.qml");
    const start=g.indexOf("    function slotPitch("),end=g.indexOf("    function linePoints(",start);
    assert.ok(start>=0 && end>start);
    const shared=vm.createContext({});
    vm.runInContext(g.slice(start,end),shared);
    assert.equal(shared.slotPitch(470,48),10);
    assert.match(g,/const step = slotPitch\(width, slots\)/);
    const input={runs:[{value:true,points:[{x:0,y:4},{x:470,y:4}]}],marks:[]};
    const result=JSON.parse(shared.segmentTimeFrame(JSON.stringify(input),470,48));
    assert.equal(result.runs[0].points.length,48);
    assert.equal(result.runs[0].points[1].x,10);
    assert.equal(result.runs[0].points[47].x,470);
    const partial={runs:[{value:false,points:[{x:25,y:26},{x:40,y:26}]},{value:true,points:[{x:60,y:26},{x:60,y:4},{x:95,y:4}]}],marks:[{x:60,selected:true}]};
    const out=JSON.parse(shared.segmentTimeFrame(JSON.stringify(partial),100,11));
    assert.deepEqual(out.runs[0].points,[{x:25,y:26},{x:30,y:26},{x:40,y:26}]);
    assert.deepEqual(out.runs[1].points.slice(0,3),[{x:60,y:26},{x:60,y:4},{x:70,y:4}]);
    assert.deepEqual(out.marks,partial.marks);
    assert.equal(out.runs[1].points.at(-1).x,95);
    const empty=JSON.stringify({runs:[],marks:[]});
    assert.equal(shared.segmentTimeFrame(empty,100,48),empty);
});

test("TM7a telemetry resource report preserves unknowns and strips non-count data",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const stream={present:false,stdoutUnits:0,stderrUnits:0};
    const u={rowCount:1,snapshotCpuEntries:2,snapshotIoEntries:null,miniCpuEntries:0,miniIoEntries:0,detailRequestFields:null,detailBaselinePresent:false,snapshot:stream,mini:stream,detail:stream,privatePayload:"omit"};
    const input={ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:u,cpuDetail:u}};
    const result=context.readTelemetry(()=>input);
    assert.equal(result.status,"observed");
    assert.equal(result.usage.primary.snapshotIoEntries,null);
    assert.equal(result.usage.primary.privatePayload,undefined);
    assert.equal(context.readTelemetry(()=>({...input,usage:{primary:{...u,rowCount:-1},cpuDetail:u}})).status,"unavailable");
    assert.equal(context.readTelemetry(()=>{throw Error("read")}).status,"unavailable");
    assert.match(read("widgets/TomographTelemetryResourcePane.qml"),/onLeftClicked: root.refresh\(\)/);
    assert.doesNotMatch(read("widgets/TomographTelemetryResourcePane.qml"),/Timer\s*\{|Process\s*\{/);
});

test("TM7b selected-detail accounting separates owners and never invents allocation",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const u={arrays:12,samples:30,limitPerSeries:132,overLimitSeries:0,selectionRetained:true};
    const input={ownerId:"kill-store",resourceId:"selected-detail-histories",status:"observed",usage:{appControl:u,cpuPlus:{...u,samples:0,selectionRetained:false}}};
    const result=context.readDetailHistory(()=>input);
    assert.equal(result.status,"observed");
    assert.equal(result.usage.appControl.samples,30);
    assert.equal(result.usage.cpuPlus.samples,0);
    assert.equal(result.usage.appControl.allocatedSlots,null);
    assert.equal(result.usage.appControl.heapBytes,null);
    assert.equal(context.readDetailHistory(()=>({...input,usage:{...input.usage,cpuPlus:{...u,overLimitSeries:13}}})).status,"unavailable");
    assert.equal(context.readDetailHistory(()=>{throw Error("read")}).status,"unavailable");
    assert.match(read("widgets/TomographResourcePane.qml"),/detailSnapshot=Accounting.readDetailHistory\(detailReader\)/);
    assert.doesNotMatch(read("widgets/TomographDetailHistoryPane.qml"),/Timer\s*\{|Process\s*\{/);
});

test("TM7c preserves independent subprocess and settlement flags",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const lifecycle={running:false,loading:true,stdoutDone:true,stderrDone:false,exited:true,expired:false};
    const idle={present:false,stdoutUnits:0,stderrUnits:0,lifecycle:{running:false,loading:false,stdoutDone:null,stderrDone:null,exited:null,expired:null}};
    const u={rowCount:1,snapshotCpuEntries:2,snapshotIoEntries:null,miniCpuEntries:0,miniIoEntries:0,detailRequestFields:null,detailBaselinePresent:false,snapshot:{present:true,stdoutUnits:4,stderrUnits:0,lifecycle:{...lifecycle,privatePayload:"omit"}},mini:idle,detail:{present:false,stdoutUnits:0,stderrUnits:0}};
    const input={ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:u,cpuDetail:u}};
    const result=context.readTelemetry(()=>input);
    assert.equal(result.status,"observed");
    assert.equal(result.usage.primary.snapshot.lifecycle.running,false);
    assert.equal(result.usage.primary.snapshot.lifecycle.loading,true);
    assert.equal(result.usage.primary.snapshot.lifecycle.stderrDone,false);
    assert.equal(result.usage.primary.snapshot.lifecycle.exited,true);
    assert.equal(result.usage.primary.snapshot.lifecycle.privatePayload,undefined);
    assert.equal(result.usage.primary.mini.lifecycle.exited,null);
    assert.equal(result.usage.primary.detail.lifecycle,null);
    assert.equal(context.readTelemetry(()=>({...input,usage:{...input.usage,primary:{...u,snapshot:{...u.snapshot,lifecycle:{...lifecycle,loading:1}}}}})).status,"unavailable");
    const owner=read("services/system/ProcessTelemetry.qml");
    assert.match(owner,/snapshot:stream\(snapshotSettlement,snapshotProcess.running,snapshotLoading\)/);
    assert.match(owner,/mini:stream\(miniSettlement,miniProbeProcess.running,miniProbeLoading\)/);
    assert.match(owner,/detail:stream\(detailSettlement,detailProbeProcess.running,detailProbeLoading\)/);
});

test("TM7d distinguishes ticket and optional completion counters",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const stream={present:false,stdoutUnits:0,stderrUnits:0};
    const u={rowCount:0,snapshotCpuEntries:0,snapshotIoEntries:0,miniCpuEntries:0,miniIoEntries:0,detailRequestFields:0,detailBaselinePresent:false,snapshot:stream,mini:stream,detail:stream};
    const off={historyTicketsIssued:10,completionProbeEnabled:false,completionCallbacksObserved:null};
    const on={historyTicketsIssued:0,completionProbeEnabled:true,completionCallbacksObserved:4};
    const input={ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:{...u,executionEvidence:off},cpuDetail:{...u,executionEvidence:on}}};
    const result=context.readTelemetry(()=>input);
    assert.equal(result.status,"observed");
    assert.equal(result.usage.primary.executionEvidence.historyTicketsIssued,10);
    assert.equal(result.usage.primary.executionEvidence.completionCallbacksObserved,null);
    assert.equal(result.usage.cpuDetail.executionEvidence.completionCallbacksObserved,4);
    assert.equal(context.readTelemetry(()=>({...input,usage:{...input.usage,primary:{...u,executionEvidence:{...off,completionCallbacksObserved:0}}}})).status,"unavailable");
    assert.equal(context.readTelemetry(()=>({...input,usage:{primary:u,cpuDetail:u}})).usage.primary.executionEvidence,null);
    const owner=read("services/system/ProcessTelemetry.qml");
    assert.match(owner,/historyTicketsIssued:historyRequestSequence/);
    assert.match(owner,/completionCallbacksObserved:processCompletionProbeEnabled \? processCompletionProbeSequence : null/);
});

test("TM7e accounts admitted attempts and settled transport outcomes independently",()=>{
    const owner=read("services/system/ProcessTelemetry.qml");
    const start=owner.indexOf("    function accountAttempt("),end=owner.indexOf("    function newAcquisitionSettlement()",start);
    const successStart=owner.indexOf("    function acquisitionSucceeded("),successEnd=owner.indexOf("    function acceptSnapshotEvent(",successStart);
    assert.ok(start>=0 && end>start && successStart>=0 && successEnd>successStart);
    const init=()=>({attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0});
    const context=vm.createContext({acquisitionCounts:{snapshot:init(),mini:init(),detail:init()}});
    vm.runInContext(owner.slice(start,end)+owner.slice(successStart,successEnd),context);
    for(let i=0;i<4;i++)context.accountAttempt("snapshot");
    context.accountSettlement("snapshot",{finished:true,expired:false,code:0,status:0,stderr:""});
    context.accountSettlement("snapshot",{finished:true,expired:false,code:1,status:0,stderr:""});
    context.accountSettlement("snapshot",{finished:true,expired:true,code:0,status:0,stderr:""});
    const counts=context.acquisitionCountReport();
    assert.equal(counts.snapshot.attempts,4);
    assert.equal(counts.snapshot.settled,3);
    assert.equal(counts.snapshot.successful,1);
    assert.equal(counts.snapshot.failed,1);
    assert.equal(counts.snapshot.expired,1);
    assert.equal(counts.mini.attempts,0);
    assert.equal(counts.detail.attempts,0);
    for(const kind of ["snapshot","mini","detail"]) {
        assert.equal(owner.split('accountAttempt("'+kind+'");').length,2);
        assert.equal(owner.split('accountSettlement("'+kind+'",state);').length,2);
    }
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const stream={present:false,stdoutUnits:0,stderrUnits:0};
    const u={rowCount:0,snapshotCpuEntries:0,snapshotIoEntries:0,miniCpuEntries:0,miniIoEntries:0,detailRequestFields:0,detailBaselinePresent:false,snapshot:stream,mini:stream,detail:stream,acquisitionCounts:counts};
    const input={ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:u,cpuDetail:u}};
    assert.equal(context.readTelemetry(()=>input).status,"observed");
    assert.equal(context.readTelemetry(()=>({...input,usage:{...input.usage,primary:{...u,acquisitionCounts:{...counts,snapshot:{...counts.snapshot,settled:5}}}}})).status,"unavailable");
});

test("TM7f bounded wall-clock timing rejects backward observations",()=>{
    const owner=read("services/system/ProcessTelemetry.qml");
    const start=owner.indexOf("    function accountAttempt("),end=owner.indexOf("    function newAcquisitionSettlement()",start);
    const successStart=owner.indexOf("    function acquisitionSucceeded("),successEnd=owner.indexOf("    function acceptSnapshotEvent(",successStart);
    let now=1000;
    const init=()=>({attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0});
    const context=vm.createContext({Date:{now:()=>now},acquisitionCounts:{snapshot:init(),mini:init(),detail:init()}});
    vm.runInContext(owner.slice(start,end)+owner.slice(successStart,successEnd),context);
    const state={finished:true,expired:false,code:0,status:0,stderr:""};
    context.accountAttempt("snapshot");now=1040;context.accountSettlement("snapshot",state);
    now=1200;context.accountAttempt("snapshot");now=1280;context.accountSettlement("snapshot",state);
    let t=context.acquisitionCountReport().snapshot.timing;
    assert.equal(t.intervalMs,200);assert.equal(t.durationMs,80);assert.equal(t.durationCount,2);
    assert.equal(t.durationTotalMs,120);assert.equal(t.durationMaxMs,80);
    now=900;context.accountAttempt("snapshot");now=850;context.accountSettlement("snapshot",state);
    t=context.acquisitionCountReport().snapshot.timing;
    assert.equal(t.intervalMs,null);assert.equal(t.durationMs,null);assert.equal(t.durationCount,2);
    assert.equal(t.clockRejects,2);
    assert.equal(context.acquisitionCountReport().mini.timing.durationCount,0);
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const stream={present:false,stdoutUnits:0,stderrUnits:0};
    const counts=context.acquisitionCountReport();
    const u={rowCount:0,snapshotCpuEntries:0,snapshotIoEntries:0,miniCpuEntries:0,miniIoEntries:0,detailRequestFields:0,detailBaselinePresent:false,snapshot:stream,mini:stream,detail:stream,acquisitionCounts:counts};
    const input={ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:u,cpuDetail:u}};
    assert.equal(context.readTelemetry(()=>input).status,"observed");
    counts.snapshot.timing.intervalMs=0;
    assert.equal(context.readTelemetry(()=>input).status,"unavailable");
});

test("TM7g measures post-settlement handling independently",()=>{
    const owner=read("services/system/ProcessTelemetry.qml");
    const start=owner.indexOf("    function accountAttempt("),end=owner.indexOf("    function newAcquisitionSettlement()",start);
    const successStart=owner.indexOf("    function acquisitionSucceeded("),successEnd=owner.indexOf("    function acceptSnapshotEvent(",successStart);
    let now=1000;
    const init=()=>({attempts:0,settled:0,successful:0,failed:0,expired:0,lastAttemptMs:null,intervalMs:null,durationMs:null,durationCount:0,durationTotalMs:0,durationMaxMs:null,clockRejects:0,completionMs:null,completionCount:0,completionTotalMs:0,completionMaxMs:null,completionClockRejects:0});
    const context=vm.createContext({Date:{now:()=>now},acquisitionCounts:{snapshot:init(),mini:init(),detail:init()}});
    vm.runInContext(owner.slice(start,end)+owner.slice(successStart,successEnd),context);
    const state={finished:true,expired:false,code:0,status:0,stderr:""};
    context.accountAttempt("snapshot");now=1040;context.accountSettlement("snapshot",state);
    now=1050;context.accountCompletion("snapshot",1040);
    now=1200;context.accountAttempt("snapshot");now=1280;context.accountSettlement("snapshot",state);
    now=1300;context.accountCompletion("snapshot",1280);
    let c=context.acquisitionCountReport().snapshot;
    assert.equal(c.timing.durationTotalMs,120);
    assert.equal(c.completionTiming.lastMs,20);
    assert.equal(c.completionTiming.count,2);
    assert.equal(c.completionTiming.totalMs,30);
    assert.equal(c.completionTiming.maxMs,20);
    now=1400;context.accountAttempt("snapshot");now=1450;context.accountSettlement("snapshot",state);
    now=1440;context.accountCompletion("snapshot",1450);
    c=context.acquisitionCountReport().snapshot;
    assert.equal(c.completionTiming.lastMs,null);
    assert.equal(c.completionTiming.count,2);
    assert.equal(c.completionTiming.clockRejects,1);
    assert.equal(context.acquisitionCountReport().mini.completionTiming.count,0);
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const stream={present:false,stdoutUnits:0,stderrUnits:0};
    const counts=context.acquisitionCountReport();
    const u={rowCount:0,snapshotCpuEntries:0,snapshotIoEntries:0,miniCpuEntries:0,miniIoEntries:0,detailRequestFields:0,detailBaselinePresent:false,snapshot:stream,mini:stream,detail:stream,acquisitionCounts:counts};
    const input={ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:u,cpuDetail:u}};
    assert.equal(context.readTelemetry(()=>input).status,"observed");
    counts.snapshot.completionTiming.count=4;
    assert.equal(context.readTelemetry(()=>input).status,"unavailable");
});

test("TM7h overview compares six paths without fabricating missing timing",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const mk=(attempts,total,max,count)=>({attempts,settled:attempts,completionTiming:{count,totalMs:total,maxMs:max,clockRejects:0},timing:{durationMaxMs:100}});
    const snapshot={status:"observed",usage:{primary:{acquisitionCounts:{snapshot:mk(10,20,5,10),mini:mk(20,100,10,20),detail:mk(0,0,null,0)}},cpuDetail:{acquisitionCounts:{snapshot:mk(0,0,null,0),mini:mk(0,0,null,0),detail:mk(5,80,30,5)}}}};
    assert.equal(context.executionOverview(snapshot,"handler")[0].id,"primary/mini");
    assert.equal(context.executionOverview(snapshot,"max")[0].id,"cpuDetail/detail");
    assert.equal(context.executionOverview(snapshot,"attempts")[0].attempts,20);
    assert.equal(context.executionOverview(snapshot,"handler").length,6);
    assert.equal(context.executionOverview(snapshot,"handler")[5].handlerMs,null);
    assert.equal(context.executionOverview({status:"not-read"}).length,0);
    assert.doesNotMatch(read("widgets/TomographExecutionOverview.qml"),/Timer\s*\{|Process\s*\{|readTelemetry\(/);
});

test("TM7i manual intervals require same owner lifetime and increasing time",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),context);
    const make=(attempts,total,count,lifetime="a")=>{
        const c={attempts,settled:attempts,successful:attempts,failed:0,expired:0,completionTiming:{count,totalMs:total,clockRejects:0}};
        const u={accountingLifetime:lifetime,acquisitionCounts:{snapshot:c,mini:c,detail:c}};
        return {status:"observed",usage:{primary:u,cpuDetail:u}};
    };
    const a={atMs:1000,snapshot:make(10,50,10)};
    const b={atMs:3000,snapshot:make(14,80,14)};
    let result=context.executionInterval(a,b);
    assert.equal(result.elapsedMs,2000);
    assert.equal(result.rows.length,6);
    assert.equal(result.rows[0].attempts,4);
    assert.equal(result.rows[0].attemptRate,2);
    assert.equal(result.rows[0].handlerMs,30);
    assert.equal(result.rows[0].handlerSamples,4);
    assert.equal(context.executionInterval(a,a).status,"invalid-clock");
    assert.equal(context.executionInterval(a,{atMs:3000,snapshot:make(14,80,14,"b")}).rows[0].status,"lifetime-unknown-or-changed");
    assert.equal(context.executionInterval(a,{atMs:3000,snapshot:make(9,40,9)}).rows[0].status,"counter-reset");
    assert.equal(context.executionInterval(a,{atMs:3000,snapshot:a.snapshot}).rows[0].handlerMs,null);
    assert.equal(context.executionInterval(null,b).status,"no-pair");
    assert.doesNotMatch(read("widgets/TomographExecutionInterval.qml"),/Timer\s*\{|Process\s*\{|readTelemetry\(/);
});

test("TM7i interval pane does not shadow QQuickItem final baseline property",()=>{
    const pane=read("widgets/TomographTelemetryResourcePane.qml");
    assert.doesNotMatch(pane,/\bproperty\s+\w+\s+baseline\s*:/);
    assert.match(pane,/property var accountingBaseline: null/);
    assert.match(pane,/Accounting\.executionInterval\(accountingBaseline,accountingCurrent\)/);
    assert.match(pane,/onBaselineRequested: root\.accountingBaseline=root\.accountingCurrent/);
    assert.match(pane,/onClearRequested: root\.accountingBaseline=null/);
});

test("TM7j self accounting retains scalar observation evidence without mutating prior snapshots",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ActivityHistory.js"),context);
    const a=context.createSelfAccounting();
    context.accountReport(a,true,100,104);
    context.accountReport(a,false,105,107);
    context.accountReport(a,false,110,109);
    const first=context.selfAccountingReport(a);
    assert.equal(first.reports,3);
    assert.equal(first.accepted,1);
    assert.equal(first.ignored,2);
    assert.equal(first.reportTiming.count,2);
    assert.equal(first.reportTiming.totalMs,6);
    assert.equal(first.reportTiming.maxMs,4);
    assert.equal(first.reportTiming.lastMs,null);
    assert.equal(first.reportTiming.clockRejects,1);
    context.accountRead(a,120,123);
    const second=context.selfAccountingReport(a);
    assert.equal(first.reads,0);
    assert.equal(first.readTiming.count,0);
    assert.equal(second.reads,1);
    assert.equal(second.readTiming.totalMs,3);
    context.accountRead(a,130,130);
    assert.equal(context.selfAccountingReport(a).readTiming.count,2);
    assert.equal(second.readTiming.count,1);
    assert.match(read("widgets/TomographW.qml"),/History\.accountReport\(selfAccounting,accepted,startedMs,Date.now\(\)\)/);
    assert.match(read("widgets/TomographW.qml"),/selfReader: function\(\) \{ return root.readSelfAccounting\(\); \}/);
});

test("TM7k presentation timing remains bounded and separate from observation",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ActivityHistory.js"),context);
    const a=context.createSelfAccounting();
    context.accountElapsed(a.projectionTiming,10,12);
    context.accountElapsed(a.frameTiming,20,25);
    context.accountElapsed(a.frameTiming,30,30);
    context.accountElapsed(a.paintTiming,40,43);
    context.accountElapsed(a.paintTiming,50,49);
    const first=context.selfAccountingReport(a);
    assert.equal(first.projectionTiming.totalMs,2);
    assert.equal(first.frameTiming.count,2);
    assert.equal(first.frameTiming.maxMs,5);
    assert.equal(first.paintTiming.totalMs,3);
    assert.equal(first.paintTiming.clockRejects,1);
    assert.equal(first.paintTiming.lastMs,null);
    assert.equal(first.reportTiming.count,0);
    assert.equal(first.readTiming.count,0);
    context.accountElapsed(a.paintTiming,60,65);
    assert.equal(first.paintTiming.totalMs,3);
    assert.equal(context.selfAccountingReport(a).paintTiming.totalMs,8);
    const timeline=read("widgets/TomographActivityTimeline.qml");
    const shared=read("widgets/appcontrol/ProcessMiniGraph.qml");
    assert.match(timeline,/explicitPaintObserver: function\(startedMs\)/);
    assert.match(shared,/property var explicitPaintObserver: null/);
    assert.match(shared,/if\(startedMs!==null\) observer\(startedMs\)/);
});

test("TM7l self interval compares resident owner snapshots without inventing measurements",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ActivityHistory.js"),context);
    const a=context.createSelfAccounting();
    context.accountReport(a,true,100,103);
    const first={atMs:1000,observation:context.selfAccountingReport(a)};
    context.accountReport(a,false,110,115);
    context.accountRead(a,120,122);
    context.accountElapsed(a.projectionTiming,130,134);
    context.accountElapsed(a.paintTiming,140,139);
    const next={atMs:3000,observation:context.selfAccountingReport(a)};
    const result=context.selfInterval(first,next);
    assert.equal(result.status,"observed");
    assert.equal(result.elapsedMs,2000);
    assert.equal(result.counts.reports,1);
    assert.equal(result.counts.accepted,0);
    assert.equal(result.counts.ignored,1);
    assert.equal(result.counts.reads,1);
    assert.equal(result.rows.length,5);
    assert.equal(result.rows[0].totalMs,5);
    assert.equal(result.rows[2].rate,0.5);
    assert.equal(result.rows[3].totalMs,null);
    assert.equal(result.rows[3].rate,0);
    assert.equal(result.rows[4].clockRejects,1);
    assert.equal(result.rows[4].totalMs,null);
    assert.equal(context.selfInterval(first,first).status,"invalid-clock");
    assert.equal(context.selfInterval(next,{...first,atMs:4000}).status,"counter-reset");
    assert.equal(context.selfInterval(null,next).status,"no-pair");
    const owner=read("widgets/TomographW.qml");
    assert.match(owner,/property var selfIntervalBaseline: null/);
    assert.match(owner,/onSelfBaselineRequested: root\.selfIntervalBaseline=root\.selfIntervalCurrent/);
    assert.match(owner,/onSelfBaselineCleared: root\.selfIntervalBaseline=null/);
});

test("GUI7 curated inventory is sorted and coverage never implies complete discovery",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ServiceCatalog.js"),context);
    const original=context.entries();
    const sorted=context.orderedEntries(original);
    assert.equal(sorted.length,original.length);
    assert.equal(sorted[0].label,"Alarm Service");
    assert.equal(original[0].label,"Weather Service");
    const totals=context.coverageSummary(sorted);
    assert.equal(totals.catalogued,17);
    assert.equal(totals.activity,16);
    assert.equal(totals.resources,4);
    assert.equal(totals.comparison,2);
    assert.equal(totals.totalServices,null);
    assert.equal(context.coverage("tomograph-self").comparison,true);
    assert.equal(context.coverage("sound-library-service").resources,false);
    assert.match(read("widgets/TomographW.qml"),/sourceComponent: TomographSubjectOverview/);
});

test("GUI8 selected channel is stable and all channels remain explicitly available",()=>{
    const context=vm.createContext({});
    vm.runInContext(read("services/tomograph/ActivityHistory.js"),context);
    const ids=context.channelIds("ALL");
    assert.equal(ids.length,33);
    assert.equal(context.displayChannels(ids,"",false).length,1);
    assert.equal(context.selectedChannel(ids,"soundLoaded"),"soundLoaded");
    assert.equal(context.displayChannels(ids,"soundLoaded",false)[0],"soundLoaded");
    assert.equal(context.displayChannels(ids,"soundLoaded",true).length,33);
    const filtered=context.channelIds("SOUND");
    assert.equal(context.selectedChannel(filtered,"miniLoading"),"soundBusy");
    assert.equal(context.displayChannels([],"",false).length,0);
    assert.equal(context.channelValueText("soundBusy",false),"Not busy");
    assert.equal(context.channelValueText("soundLoaded",null),"No report in this window");
    assert.equal(context.channelValueText("connectionsPublicSources",0),"0 entries");
    assert.equal(context.channelValueText("hubLayoutIssue",""),"No issue reported");
    for(const id of ids) assert.notEqual(context.channelDescription(id),"No channel description available.");
    const t=read("widgets/TomographActivityTimeline.qml");
    assert.match(t,/property bool showAllChannels: false/);
    assert.match(t,/model: root.displayedChannels/);
    assert.match(t,/History\.channelDescription\(root.selectedChannel\)/);
});

test("GUI9 responsive instruments use bounded rails and multi-column wide layouts",()=>{
    const window=read("widgets/TomographW.qml");
    const overview=read("widgets/TomographSubjectOverview.qml");
    const execution=read("widgets/TomographExecutionOverview.qml");
    const memory=read("widgets/TomographTelemetryMemoryPane.qml");
    const telemetry=read("widgets/TomographTelemetryResourcePane.qml");
    assert.match(window,/wideLayout: width >= 900/);
    assert.match(window,/Math.min\(parent.width, tomographBody.wideLayout \? 660 : 480\)/);
    assert.match(window,/labelFontSize: tomographBody.wideLayout \? 15 : 11/);
    for(const pane of [overview,execution,memory]){
        assert.match(pane,/columns: root.wideLayout \? 2 : 1/);
        assert.match(pane,/height: (?:purposeTitle|heading).implicitHeight/);
        assert.match(pane,/TextHashGlow \{ safeSource:/);
    }
    assert.match(telemetry,/Math.min\(parent.width,root.wideLayout \? 720 : 520\)/);
});

test("GUI10 comparison exposes readings without inventing invalid differences",()=>{
    const c=vm.createContext({});
    vm.runInContext(read("services/tomograph/ActivityHistory.js"),c);
    const a=c.createSelfAccounting();
    const first={atMs:1000,observation:c.selfAccountingReport(a)};
    c.accountReport(a,true,0,3);
    const second={atMs:2000,observation:c.selfAccountingReport(a)};
    const rows=c.selfComparisonReadings(first,second);
    assert.equal(rows.length,6);
    assert.equal(rows[0].metrics[0].reference,0);
    assert.equal(rows[0].metrics[0].latest,1);
    assert.equal(rows[0].metrics[0].difference,1);
    assert.equal(rows[1].metrics[1].reference,null);
    assert.equal(rows[1].metrics[1].latest,3);
    assert.equal(rows[1].metrics[1].difference,3);
    assert.equal(c.selfComparisonReadings(null,second)[0].metrics[0].difference,null);
    assert.equal(c.selfComparisonReadings(first,first)[0].metrics[0].difference,null);
    const t=vm.createContext({});
    vm.runInContext(read("services/tomograph/ResourceAccounting.js"),t);
    const sample=(n,lifetime)=>({accountingLifetime:lifetime,acquisitionCounts:{snapshot:{attempts:n,settled:n,successful:n,failed:0,expired:0,completionTiming:{count:n,totalMs:n*5,clockRejects:0}}}});
    const wrap=(n,atMs,lifetime)=>({atMs,snapshot:{status:"observed",usage:{primary:sample(n,lifetime),cpuDetail:null}}});
    const ref=wrap(2,1000,"fixture"), latest=wrap(4,2000,"fixture");
    const pairs=t.comparisonReadings(ref,latest);
    assert.equal(pairs.length,6);
    assert.equal(pairs[0].metrics[0].reference,2);
    assert.equal(pairs[0].metrics[0].latest,4);
    assert.equal(pairs[0].metrics[0].difference,2);
    assert.equal(pairs[0].metrics[2].difference,10);
    assert.equal(t.comparisonReadings(ref,wrap(4,2000,"new"))[0].metrics[0].difference,null);
    assert.equal(t.comparisonReadings(ref,wrap(4,2000,"new"))[0].metrics[0].latest,4);
    assert.equal(t.comparisonReadings(null,latest)[0].metrics[0].reference,null);
    assert.equal(t.comparisonReadings(null,latest)[0].metrics[0].latest,4);
});

test("GUI11a source audit enumerates pinned definitions without claiming live service discovery",()=>{
    const c=vm.createContext({});
    vm.runInContext(read("services/tomograph/SourceInventory.js"),c);
    vm.runInContext(read("services/tomograph/ServiceCatalog.js"),c);
    const snapshot=c.audit();
    const rows=c.domainRows(snapshot,c.entries());
    assert.equal(snapshot.revision,"d978e1b8dea3d70cc49ef1519d5ccda577110594");
    assert.equal(rows.length,35);
    assert.equal(rows.reduce((n,x)=>n+x.files,0),977);
    assert.equal(rows.reduce((n,x)=>n+x.definitions,0),296);
    assert.equal(rows.reduce((n,x)=>n+x.registered,0),17);
    assert.equal(new Set(rows.flatMap(x=>x.paths.map(y=>y.path))).size,296);
    assert.equal(rows.find(x=>x.domain==="hospital").definitions,46);
    assert.equal(rows.find(x=>x.domain==="hospital").registered,0);
    assert.equal(rows.find(x=>x.domain==="weather").definitions,41);
    assert.equal(rows.find(x=>x.domain==="system").registered,2);
    assert.equal(rows.find(x=>x.domain==="identity").definitions,0);
    assert.match(read("widgets/TomographSourceInventory.qml"),/NOT CLASSIFIED/);
    assert.doesNotMatch(read("widgets/TomographSourceInventory.qml"),/Timer\s*\{|Process\s*\{|FileView\s*\{/);
});

test("GUI11b system responsibility review covers all system definitions",()=>{
    const c=vm.createContext({});
    vm.runInContext(read("services/tomograph/SourceInventory.js"),c);
    const snapshot=c.audit();
    const rows=c.domainRows(snapshot,[]);
    const system=rows.find(x=>x.domain==="system");
    assert.equal(system.paths.length,13);
    assert.equal(system.paths.filter(x=>x.classification).length,13);
    assert.equal(rows.flatMap(x=>x.paths).filter(x=>x.classification).length,49);
    assert.equal(system.paths.find(x=>x.path.endsWith("/GraphHistory.qml")).classification.kind,"Presentation helper");
    assert.equal(system.paths.find(x=>x.path.endsWith("/BaselinePilotOwner.qml")).classification.kind,"Experimental collector");
    assert.equal(system.paths.find(x=>x.path.endsWith("/SystemTelemetry.qml")).classification.kind,"Collector");
    assert.equal(system.paths.find(x=>x.path.endsWith("/ProcessTelemetry.qml")).catalogued,false);
});

test("GUI11c owner grouping preserves reviewed definitions without double counting",()=>{
    const c=vm.createContext({});
    vm.runInContext(read("services/tomograph/SourceInventory.js"),c);
    const rows=c.domainRows(c.audit(),[]);
    assert.equal(rows.find(x=>x.domain==="kill").paths.filter(x=>x.classification).length,7);
    const groups=c.ownerGroups();
    const paths=groups.flatMap(g=>g.paths.map(p=>p.path));
    assert.equal(paths.length,49);
    assert.equal(new Set(paths).size,49);
    assert.equal(groups[0].paths.length,14);
    assert.equal(groups[1].paths.length,3);
    assert.equal(groups[2].paths.length,3);
    assert.equal(groups[0].paths.some(p=>p.path.endsWith("/ProcessTelemetry.qml")),true);
    assert.equal(groups[0].paths.some(p=>p.path.endsWith("/KillStore.qml")),true);
    assert.equal(groups[2].paths.some(p=>p.path.endsWith("/KillResourceEvidence.qml")),true);
});

test("GUI11d weather and audio ownership distinguishes shared stores, demand and probes",()=>{
    const c=vm.createContext({});
    vm.runInContext(read("services/tomograph/SourceInventory.js"),c);
    const rows=c.domainRows(c.audit(),[]);
    const weather=rows.find(x=>x.domain==="weather"),audio=rows.find(x=>x.domain==="audio");
    assert.equal(weather.paths.filter(x=>x.classification).length,13);
    assert.equal(audio.paths.filter(x=>x.classification).length,2);
    const groups=c.ownerGroups();
    assert.equal(groups[3].paths.length,7);
    assert.equal(groups[4].paths.length,6);
    assert.equal(groups[5].paths.length,1);
    assert.equal(groups[6].paths.length,2);
    assert.equal(groups[3].paths.filter(x=>x.kind==="Collector").length,2);
    assert.equal(groups[4].paths.filter(x=>x.kind==="Demand-driven collector").length,4);
    assert.equal(groups[6].paths.some(x=>x.kind==="Standalone verification"),true);
    assert.equal(groups[3].paths.filter(x=>x.kind==="Persistent cache").length,2);
});

test("GUI11e separates Hub storage, shared projections, Hospital control and fixture ownership",()=>{
    const c=vm.createContext({});
    vm.runInContext(read("services/tomograph/SourceInventory.js"),c);
    const rows=c.domainRows(c.audit(),[]);
    assert.equal(rows.find(x=>x.domain==="hub").paths.filter(x=>x.classification).length,8);
    assert.equal(rows.find(x=>x.domain==="hospital").paths.filter(x=>x.classification).length,6);
    const groups=c.ownerGroups();
    assert.equal(groups[7].paths.length,7);
    assert.equal(groups[8].paths.length,6);
    assert.equal(groups[7].paths.find(x=>x.path.endsWith("/ApolloHubLiveBridge.qml")).kind,"Read-only bridge");
    assert.equal(groups[7].paths.find(x=>x.path.endsWith("/NotesJsonWriterBridge.qml")).kind,"Storage worker bridge");
    assert.equal(groups[8].paths.find(x=>x.path.endsWith("/HospitalRemoteWatcher.qml")).kind,"Demand-driven collector");
    assert.equal(groups[8].paths.find(x=>x.path.endsWith("/HospitalDoctorRuntimeService.qml")).kind,"Runtime control bridge");
    assert.equal(groups[6].paths.some(x=>x.kind==="Experimental adapter"),true);
    assert.equal(new Set(groups.flatMap(g=>g.paths.map(p=>p.path))).size,49);
});

test("GUI12b system comparison guards lifetime and time and preserves signed row changes",()=>{
    const A=new Function(read("services/tomograph/SystemAccounting.js")+";return {normalize,compare};")();
    const fixture=(n,rows,lifetime="one")=>({lifetime,attempts:n,successful:n,failed:0,expired:0,timed:n,totalMs:n*5,clockRejects:0,thermalRows:rows,fanRows:0,systemRows:2,loading:false,custodyPending:false,maxMs:n?5:null,lastMs:n?5:null});
    const a={atMs:1000,reading:fixture(2,8)},b={atMs:2000,reading:fixture(4,5)};
    const result=A.compare(a,b);
    assert.equal(result.status,"observed");
    assert.equal(result.elapsedMs,1000);
    assert.equal(result.rows[0].metrics[0].difference,2);
    assert.equal(result.rows[0].rate,2);
    assert.equal(result.rows[1].metrics[1].difference,10);
    assert.equal(result.rows[2].metrics[0].difference,-3);
    assert.equal(A.compare(a,a).status,"invalid-clock");
    assert.equal(A.compare(a,{...b,reading:fixture(4,5,"two")}).rows[0].metrics[0].difference,null);
    assert.equal(A.compare(a,{...b,reading:fixture(1,5)}).status,"counter-reset");
    assert.equal(A.compare(a,{...b,reading:fixture(2,5)}).rows[1].metrics[1].difference,null);
    assert.equal(A.compare(null,b).rows[0].metrics[0].latest,4);
    assert.equal(A.normalize({...fixture(2,5),attempts:1}),null);
    assert.equal(A.normalize({...fixture(2,5),private:"secret"}).private,undefined);
    const bank=p.create();
    assert.equal(p.append(bank,"systemLoading","secret",1000),false);
    assert.equal(p.append(bank,"systemLoading",true,1000),true);
    assert.equal(p.append(bank,"systemLoading",false,2000),true);
    assert.equal(p.timeline(bank,"SYSTEM").marks.length,2);
});

test("GUI13a Weather owner counts separate transport and context-gated handler work",()=>{
    const s=read("services/weather/WeatherService.qml");
    const first=s.indexOf("    function newProviderAccounting()");
    const boundary=s.indexOf("    property var cacheStore:",first);
    const body=s.slice(first,boundary).replace(/    property var providerAccounting:/,"    const providerAccounting=");
    const A=new Function("let loading=false,aqiLoading=false,hourlyForecast=[1,2],dailyForecast=[1],airQualityForecast=[];"+body+";return {providerAccounting,accountProviderExit,accountProviderStream,readProviderAccounting};")();
    A.providerAccounting.primary.attempts++;
    A.accountProviderExit("primary",0);
    A.accountProviderStream("primary",true,100,105);
    A.providerAccounting.fallback.attempts++;
    A.accountProviderExit("fallback",22);
    A.accountProviderStream("fallback",false,100,110);
    A.accountProviderStream("airQuality",true,110,100);
    const x=A.readProviderAccounting();
    assert.equal(x.paths.primary.attempts,1);
    assert.equal(x.paths.primary.zeroExits,1);
    assert.equal(x.paths.primary.handlerMs,5);
    assert.equal(x.paths.primary.handlerTimed,1);
    assert.equal(x.paths.fallback.nonzeroExits,1);
    assert.equal(x.paths.fallback.discardedStreams,1);
    assert.equal(x.paths.fallback.handlerTimed,0);
    assert.equal(x.paths.airQuality.clockRejects,1);
    assert.equal(x.paths.airQuality.handlerTimed,0);
    assert.equal(x.hourlyRows,2);
    assert.equal(x.dailyRows,1);
    assert.equal(x.aqiRows,0);
    x.paths.primary.attempts=99;
    assert.equal(A.readProviderAccounting().paths.primary.attempts,1);
    assert.equal((s.match(/^    Process \{/gm)||[]).length,3);
    assert.equal((s.match(/^    Timer \{/gm)||[]).length,1);
    assert.equal((s.match(/weatherService\.accountProviderExit\(/g)||[]).length,3);
    assert.equal((s.match(/weatherService\.accountProviderStream\(/g)||[]).length,3);
    assert.equal((s.match(/weatherService\.providerAccounting\.\w+\.attempts\+\+/g)||[]).length,3);
});
