const {test}=require("node:test"),assert=require("node:assert/strict"),fs=require("node:fs"),path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const C=new Function(read("services/tomograph/ServiceCatalog.js")+";return {entries,evidenceLinks};")();
const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {filters};")();
test("only audited services expose evidence shortcuts",()=>{
    const rows=C.entries();
    assert.equal(rows.filter(r=>C.evidenceLinks(r.id).activity).length,100);
    assert.equal(rows.filter(r=>C.evidenceLinks(r.id).resource).length,6);
    for(const row of rows){
        const e=C.evidenceLinks(row.id);
        if(e.activity)assert.ok(H.filters().includes(e.activity));
    }
    assert.deepEqual(C.evidenceLinks("kill-store"),{activity:"KILL",resource:"mini-history-bank"});
    assert.deepEqual(C.evidenceLinks("unknown"),{activity:"",resource:""});
    assert.deepEqual(C.evidenceLinks("constructor"),{activity:"",resource:""});
});
test("shortcuts navigate only, resource read remains manual",()=>{
    const w=read("widgets/TomographW.qml");
    assert.match(w,/root.chooseSubject\(modelData.id\)/);
    assert.match(w,/root.chooseMode\(modelData.label\)/);
    assert.match(w,/selectHistoryFilter\(id ===/);
    assert.match(w,/Resource measurements have not been connected for this subject/);
    assert.doesNotMatch(w,/resourceReader\(\)/);
});

test("new owner channels have bounded payloads and explicit lanes",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {extraObservation};")();
    const b=H.create();
    assert.equal(H.append(b,"notificationStorage","private message",1),false);
    assert.equal(H.append(b,"alarmStorage","private name",2),false);
    assert.equal(H.append(b,"notificationActive",true,3),true);
    assert.equal(H.append(b,"alarmRinging",true,4),true);
    assert.equal(H.timeline(b,"NOTIFY").marks[0].lane,"NOTIFY");
    assert.equal(H.timeline(b,"ALARM").marks[0].lane,"ALARM");
    assert.equal(O.extraObservation("alarm-service",null,null,null,true,false,"ready").health,"UNKNOWN");
    assert.equal(O.extraObservation("notifications-service",true,true,"save-error").health,"OWNER REPORTS STORAGE ERROR");
    assert.equal(O.extraObservation("alarm-service",null,null,null,true,false,"arbitrary"),null);
});

test("storage owner observations reject content and preserve unknown health",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline,filters};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {storageObservation};")();
    const b=H.create();
    assert.equal(H.append(b,"todoStorage","private task",1),false);
    assert.equal(H.append(b,"notesStorage","private note",2),false);
    assert.equal(H.append(b,"notesAttachmentBusy","private attachment",3),false);
    assert.equal(H.append(b,"todoStorage","saving",4),true);
    assert.equal(H.append(b,"notesStorage","unsupported",5),true);
    assert.equal(H.append(b,"notesAttachmentBusy",true,6),true);
    assert.equal(H.timeline(b,"TODO").marks.length,1);
    assert.equal(H.timeline(b,"NOTES").marks.length,2);
    assert.equal(O.storageObservation("apollo-hub-todo-store","ready").health,"UNKNOWN");
    assert.equal(O.storageObservation("apollo-hub-notes-store",null,"unsupported",false).health,"OWNER REPORTS UNSUPPORTED FORMAT");
    assert.equal(O.storageObservation("apollo-hub-store","ready","ready",true),null);
    assert.equal(C.evidenceLinks("apollo-hub-store").activity,"HUB");
    assert.equal(H.filters().length,101);
});

test("place storage is observed without location or sound activation",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {storageObservation};")();
    const b=H.create();
    assert.equal(H.append(b,"placeStorage","private address",1),false);
    assert.equal(H.append(b,"placeStorage","saving",2),true);
    assert.equal(H.timeline(b,"PLACE").marks.length,1);
    assert.equal(O.storageObservation("place-registry",null,null,null,"ready").health,"UNKNOWN");
    assert.equal(O.storageObservation("place-registry",null,null,null,"error").health,"OWNER REPORTS STORAGE ERROR");
    assert.equal(C.evidenceLinks("sound-library-service").activity,"SOUND");
    const w=read("widgets/TomographW.qml"),s=read("shell.qml");
    assert.match(s,/placeStorage: PlaceRegistry.storageState/);
    assert.doesNotMatch(w,/SoundLibraryService|homePlace|effectivePlace/);
});

test("registry counts are numeric membership evidence, not execution",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {registryObservation};")();
    const b=H.create();
    assert.equal(H.append(b,"spatialRegistrations",0,1),true);
    assert.equal(H.append(b,"favoriteMemberships",["private key"],2),false);
    assert.equal(H.append(b,"favoriteMemberships",-1,2),false);
    assert.equal(H.append(b,"favoriteMemberships",1.5,2),false);
    assert.equal(H.append(b,"favoriteMemberships",2,2),true);
    assert.equal(H.timeline(b,"SPATIAL").marks.length,1);
    assert.equal(H.timeline(b,"FAVORITES").marks.length,1);
    assert.equal(O.registryObservation("spatial-widget-registry",0).health,"UNKNOWN");
    assert.equal(O.registryObservation("favorites-service",null,1,2,3,4).instance,"BACKING STORE CONNECTED");
    assert.equal(O.registryObservation("favorites-service",null,1,2,3,null),null);
    assert.equal(C.evidenceLinks("connections-registry").activity,"CONNECT");
});

test("Hub validation is consumer evidence, not disk readiness",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {hubLayoutObservation};")();
    const b=H.create();
    assert.equal(H.append(b,"hubLayoutIssue",null,1),false);
    assert.equal(H.append(b,"hubLayoutIssue",'{"private":"layout"}',1),false);
    assert.equal(H.append(b,"hubLayoutIssue","",1),true);
    assert.equal(H.append(b,"hubLayoutIssue","INVALID_JSON",2),true);
    assert.equal(H.timeline(b,"HUB").marks.length,2);
    assert.equal(O.hubLayoutObservation("apollo-hub-store","").health,"UNKNOWN");
    assert.equal(O.hubLayoutObservation("apollo-hub-store","UNSUPPORTED_VERSION").health,"CONSUMER REPORTS LAYOUT REJECTION");
    assert.equal(O.hubLayoutObservation("apollo-hub-store","ready"),null);
    assert.match(read("shell.qml"),/hubLayoutIssue: apolloHubWindow \? apolloHubWindow.layoutStorageIssue : null/);
    assert.doesNotMatch(read("widgets/TomographW.qml"),/layoutJson|SoundLibraryService|ConnectionsRegistry\.summary/);
});

test("passive owner channels reject malformed payloads and preserve unknown health",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {passiveOwnerObservation};")();
    const b=H.create();
    for(const id of ["connectionsPublicSources","connectionsKeyRequired","connectionsUnverifiedAccounts"]){
        for(const v of [null,-1,1.5,"secret",{},true]) assert.equal(H.append(b,id,v,1),false);
        assert.equal(H.append(b,id,0,2),true);
    }
    for(const id of ["soundBusy","soundLoaded"]){
        for(const v of [null,0,"private name",{}]) assert.equal(H.append(b,id,v,1),false);
        assert.equal(H.append(b,id,false,2),true);
    }
    assert.equal(H.timeline(b,"CONNECT").marks.length,3);
    assert.equal(H.timeline(b,"SOUND").marks.length,2);
    assert.equal(O.passiveOwnerObservation("connections-registry",0,0,0).health,"UNKNOWN");
    assert.equal(O.passiveOwnerObservation("connections-registry",0,0,null),null);
    assert.equal(O.passiveOwnerObservation("sound-library-service",null,null,null,false,false).health,"UNKNOWN");
    assert.equal(O.passiveOwnerObservation("sound-library-service",null,null,null,null,false),null);
    const report=read("services/tomograph/OwnerReports.qml");
    assert.doesNotMatch(report,/Process\s*\{|Timer\s*\{|FileView\s*\{|ConnectionsRegistry|SoundLibraryService|Quickshell.Io/);
    assert.doesNotMatch(read("shell.qml"),/ConnectionsRegistry\.summary|SoundLibraryService\.(busy|loaded)/);
    assert.match(read("services/connections/ConnectionsRegistry.qml"),/onSummaryChanged: publishTomographSummary/);
    assert.match(read("services/sounds/SoundLibraryService.qml"),/onBusyChanged: publishTomographState/);
});

test("stable navigation keeps the subject and mode independent",()=>{
    const w=read("widgets/TomographW.qml");
    const subject=w.slice(w.indexOf("function chooseSubject"),w.indexOf("function chooseMode"));
    const mode=w.slice(w.indexOf("function chooseMode"),w.indexOf("property bool timelineView"));
    assert.doesNotMatch(subject,/historyView\s*=|resourcesView\s*=/);
    assert.doesNotMatch(mode,/selectedServiceId\s*=|selectHistoryFilter/);
    assert.match(w,/id: modeRail/);
    assert.match(w,/delegate: ModeButton/);
    assert.match(w,/id: subjectPane/);
    assert.match(w,/id: instrumentPane/);
    assert.doesNotMatch(w,/Flickable.HorizontalFlick|openServiceActivity|openServiceResources/);
    assert.match(w,/subjectLocked: true/);
});

test("knowledge activity is bounded owner evidence, not content or resources",()=>{
    const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeline};")();
    const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {knowledgeObservation};")();
    const b=H.create();
    for(const v of [null,{},true,0,"private query","/private/path","NOT REQUESTED"]) {
        assert.equal(H.append(b,"knowledgeOutcome",v,1),false);
        assert.equal(O.knowledgeObservation("knowledge-execution",v),null);
    }
    for(const v of ["RUNNING","DRAINING","READY","FAILED","INVALID_RESPONSE","CANCELLED","TIMED_OUT"])assert.equal(H.append(b,"knowledgeOutcome",v,2),true);
    assert.equal(H.timeline(b,"KNOWLEDGE").marks.length,7);
    assert.equal(O.knowledgeObservation("knowledge-execution","READY").health,"UNKNOWN");
    assert.equal(O.knowledgeObservation("knowledge-execution","TIMED_OUT").health,"LAST REQUEST FAILED");
    assert.deepEqual(C.evidenceLinks("knowledge-execution"),{activity:"KNOWLEDGE",resource:"knowledge-execution"});
    assert.match(read("shell.qml"),/knowledgeOutcome: TomographReports.OwnerReports.knowledgeOutcome/);
    assert.match(read("services/knowledge/KnowledgeExecution.qml"),/onLastOutcomeChanged: TomographReports.OwnerReports.publishKnowledge\(lastOutcome\)/);
});

test("knowledge resource reports are detached, bounded and manually read",()=>{
 const A=Function(read("services/tomograph/KnowledgeAccountingView.js")+";return {normalize};")();
 const row={lifetime:"fixture-1",admitted:1,settled:1,ready:1,failed:0,cancelled:0,timedOut:0,launchAttempts:1,acceptedStdoutBytes:17,timed:1,totalMs:20,maxMs:20,lastMs:20,clockRejects:0};
 assert.deepEqual(A.normalize(row),row);
 for(const bad of [null,{...row,query:"private"},{...row,ready:2},{...row,launchAttempts:2},{...row,totalMs:-1}])assert.equal(A.normalize(bad),null);
 assert.match(read("shell.qml"),/knowledgeResourceReader: function\(\) \{ return TomographReports.OwnerReports.readKnowledgeAccounting\(\); \}/);
 assert.doesNotMatch(read("widgets/TomographKnowledgeResourcePane.qml"),/Timer\s*\{|Process\s*\{|Component.onCompleted/);
});

test("knowledge interval uses same owner lifetime and monotone counters",()=>{
 const A=Function(read("services/tomograph/KnowledgeAccountingView.js")+";return {compare};")();
 const row={lifetime:"fixture-1",admitted:1,settled:1,ready:1,failed:0,cancelled:0,timedOut:0,launchAttempts:1,acceptedStdoutBytes:17,timed:1,totalMs:20,maxMs:20,lastMs:20,clockRejects:0};
 const a={atMs:100,reading:row}, b={atMs:1100,reading:{...row,admitted:2,settled:2,ready:2,launchAttempts:2,acceptedStdoutBytes:34,timed:2,totalMs:50,maxMs:30,lastMs:30}};
 const result=A.compare(a,b);assert.equal(result.status,"observed");assert.equal(result.elapsedMs,1000);
 assert.equal(result.rows[0].rate,1);assert.equal(result.rows[1].metrics[1].difference,17);assert.equal(result.rows[2].metrics[1].difference,30);
 assert.equal(A.compare(a,{...b,reading:{...b.reading,lifetime:"fixture-2"}}).status,"lifetime-unknown-or-changed");
 assert.equal(A.compare(b,{...a,atMs:2100}).status,"counter-reset");
 assert.equal(A.compare(a,{...b,atMs:100}).status,"invalid-clock");
 const same=A.compare(a,{...a,atMs:1100});assert.equal(same.rows[2].metrics[1].difference,null);
 assert.equal(A.compare(null,b).status,"no-pair");
});
