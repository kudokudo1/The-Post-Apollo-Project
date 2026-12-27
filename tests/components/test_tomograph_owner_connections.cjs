const {test}=require("node:test"), assert=require("node:assert/strict"), fs=require("node:fs"), path=require("node:path");
const read=f=>fs.readFileSync(path.join(__dirname,"../..",f),"utf8");
const C=new Function(read("services/tomograph/ServiceCatalog.js")+";return {entries,evidenceLinks,coverage};")();
const H=new Function(read("services/tomograph/ActivityHistory.js")+";return {create,append,timeHistory,channelIds,channelDescription,channelValueText};")();
const O=new Function(read("services/tomograph/RuntimeObservation.js")+";return {instrumentObservation,infrastructureObservation};")();
const sources=[
    ["cherry-development-runtime","cherryRuntimeOutcome","CHERRY_RUNTIME","NOT_MOUNTED","RUNNING","ENDING","CLOSED","NOT_MOUNTED"],
    ["hyper-voice-session","voiceSessionPhase","VOICE_SESSION","IDLE","LISTENING","THINKING","PAUSED"],
    ["hyper-voice-mode-coordinator","voiceCoordinatorState","VOICE_MODES","IDLE","TALK","REVOKING","IDLE"],
    ["weather-radio-owner","weatherRadioPhase","WEATHER_RADIO","shared","starting","ready","unavailable"],
    ["weather-radio-owner","weatherRadioBusy","WEATHER_RADIO",false,true,false],
    ["weather-radio-owner","weatherRadioPlayback","WEATHER_RADIO","idle","play","pause","idle"],
    ["hub-application-audio","applicationAudioLoading","APP_AUDIO",false,true,false],
    ["connections-broker","connectionsBrokerStatus","CREDENTIAL_PROBE","NOT CHECKED","CHECKING","SERVICE_ACQUIRED"],
    ["git-journal-client","gitJournalState","GIT_JOURNAL","NOT_MOUNTED","LOAD_NOT_REQUESTED","LOAD_REQUESTED","ERROR_REPORTED","NOT_MOUNTED"],
    ["widget-geometry-store","widgetGeometryStorage","GEOMETRY_STORE","loading","ready","saving","error"],
    ["sway-output-observer","swayOutputStatus","OUTPUT_OBSERVER","idle","reading","sampled","unavailable"]
];
test("every additional subject is in the existing menu and has bounded, filtered activity only",()=>{
    const registry=C.entries();
    const bank=H.create();
    let now=100;
    for(const [id,channel,lane,...values] of sources){
        assert.ok(registry.find(r=>r.id===id));
        assert.deepEqual(C.coverage(id),{activity:true,resources:false,comparison:false});
        assert.deepEqual(C.evidenceLinks(id),{activity:lane,resource:""});
        assert.ok(H.channelIds(lane).includes(channel));
        assert.notEqual(H.channelDescription(channel),"No channel description available.");
        for(const bad of [null,{},[],"private transcript","/private/path",1,NaN]){
            assert.equal(H.append(bank,channel,bad,now++),false);
        }
        for(const v of values) {
            assert.equal(H.append(bank,channel,v,now++),true);
            assert.equal(H.append(bank,channel,v,now++),false);
        }
        const model=H.timeHistory(bank,lane,now,10000);
        assert.equal(model.marks.filter(m=>m.id===channel).length,values.length);
        assert.ok(model.marks.every(m=>m.lane===lane));
    }
    assert.equal(H.channelValueText("applicationAudioLoading",false),"Not refreshing");
});
test("new overview readouts preserve unknown health and reject absent or invented reports",()=>{
    const observe=O.instrumentObservation;
    assert.equal(observe("cherry-development-runtime","NOT_MOUNTED").activity,"NOT MOUNTED");
    assert.equal(observe("cherry-development-runtime","RUNNING").health,"UNKNOWN");
    assert.equal(observe("cherry-development-runtime","UNKNOWN_HOLD").health,"OWNER REPORTS RETIREMENT HOLD");
    assert.equal(observe("cherry-development-runtime","private worker PID"),null);
    assert.equal(observe("hyper-voice-session",null,"THINKING").health,"UNKNOWN");
    assert.equal(observe("hyper-voice-session",null,"private request"),null);
    assert.equal(observe("hyper-voice-mode-coordinator",null,null,"READ").activity,"READ");
    assert.equal(observe("hyper-voice-mode-coordinator",null,null,"private text"),null);
    assert.equal(observe("weather-radio-owner",null,null,null,"ready",false,"play").activity,"READY / NO BUSY FLAG REPORTED / DECK PLAY");
    assert.equal(observe("weather-radio-owner",null,null,null,"ready",null,"play"),null);
    assert.equal(observe("weather-radio-owner",null,null,null,"ready",false,"private station"),null);
    assert.equal(observe("hub-application-audio",null,null,null,null,null,null,true).activity,"REFRESH LOADING");
    assert.equal(observe("hub-application-audio",null,null,null,null,null,null,null),null);
    assert.equal(observe("unregistered","RUNNING"),null);
});
test("source contract traces from resident owners to actual dock, subject, activity, and overview controls",()=>{
    const w=read("widgets/TomographW.qml"), shell=read("shell.qml");
    assert.match(shell,/TomographDock\s*\{[\s\S]*?onToggleRequested: tomographWindow.toggle\(\)/);
    assert.match(w,/root.menuOpen \? root.subjectRows : \[\]/);
    assert.match(w,/onLeftClicked: root.chooseSubject\(modelData.id\)/);
    assert.match(w,/sourceComponent: TomographSubjectOverview[\s\S]*?observationText: root.selectedService \? root.observationText/);
    assert.match(w,/sourceComponent: TomographActivityTimeline[\s\S]*?filter: root.historyFilter/);
    assert.match(w,/selectHistoryFilter\(id === "" \|\| id === "tomograph-self" \? "ALL" : Catalog.evidenceLinks\(id\).activity/);
    const bindings={
        cherryRuntimeOutcome:"hyperVoiceReader.tomographCherryRuntimeOutcome",
        voiceSessionPhase:"hyperVoiceReader.tomographVoiceSessionPhase",
        voiceCoordinatorState:"hyperVoiceReader.tomographVoiceCoordinatorState",
        weatherRadioPhase:"weatherStationWindow.tomographRadioPhase",
        weatherRadioBusy:"weatherStationWindow.tomographRadioBusy",
        weatherRadioPlayback:"weatherStationWindow.tomographRadioPlayback",
        applicationAudioLoading:"team6AudioOwner.loading",
        connectionsBrokerStatus:"TomographReports.OwnerReports.brokerStatus",
        gitJournalState:'gitHost.window ? gitHost.window.tomographJournalState : "NOT_MOUNTED"',
        widgetGeometryStorage:"widgetGeometryStore.storageState",
        swayOutputStatus:"swayOutputObserver.status"
    };
    for(const [channel,owner] of Object.entries(bindings)){
        assert.ok(shell.includes(channel+": "+owner));
        assert.ok(w.includes("property var "+channel+": null"));
        assert.ok(w.includes('recordActivity("'+channel+'", root.'+channel+')'));
        assert.ok(w.includes("on"+channel[0].toUpperCase()+channel.slice(1)+"Changed: recordActivity"));
    }
    const v=read("modules/HyperVoice.qml"), weather=read("widgets/weather/WeatherStationW.qml");
    assert.match(v,/tomographCherryRuntimeOutcome: developmentRuntimeLoader.item\s*\? developmentRuntimeLoader.item.outcome : "NOT_MOUNTED"/);
    assert.match(v,/tomographVoiceSessionPhase: voiceSession.phase/);
    assert.match(v,/tomographVoiceCoordinatorState: compactAudioCoordinator.held/);
    assert.match(weather,/tomographRadioPhase: ownedWeatherRadio.phase/);
    assert.match(weather,/tomographRadioBusy: ownedWeatherRadio.busy/);
    assert.match(weather,/tomographRadioPlayback: ownedWeatherRadio.deckObservation.state/);
    assert.doesNotMatch(w,/Process\s*\{|Timer\s*\{|FileView\s*\{|pendingTranscript|reviewedText|runtimeIdentity|sinkInputs/);
});

test("infrastructure status does not initialize a probe, load or writer",()=>{
    const observe=O.infrastructureObservation;
    for(const status of ["NOT CHECKED","CHECKING","SERVICE_ACQUIRED","SERVICE_NOT_RUNNING","DBUS_PROBE_TOOL_MISSING","SESSION_BUS_UNAVAILABLE","UNEXPECTED_DBUS_RESPONSE","UNVERIFIED"])
        assert.equal(observe("connections-broker",status).health,"UNKNOWN");
    assert.equal(observe("connections-broker","private key"),null);
    assert.equal(observe("git-journal-client",null,"NOT_MOUNTED").activity,"NOT MOUNTED");
    assert.equal(observe("git-journal-client",null,"LOAD_REQUESTED").health,"UNKNOWN");
    assert.equal(observe("git-journal-client",null,"ERROR_REPORTED").health,"OWNER REPORTS JOURNAL ERROR");
    assert.equal(observe("git-journal-client",null,"private repository"),null);
    assert.equal(observe("widget-geometry-store",null,null,"ready").health,"UNKNOWN");
    assert.equal(observe("widget-geometry-store",null,null,"unsupported").health,"OWNER REPORTS UNSUPPORTED FORMAT");
    assert.equal(observe("widget-geometry-store",null,null,"/private/file"),null);
    assert.equal(observe("sway-output-observer",null,null,null,"sampled").health,"UNKNOWN");
    assert.equal(observe("sway-output-observer",null,null,null,"unavailable").health,"LAST SAMPLE UNAVAILABLE");
    assert.equal(observe("sway-output-observer",null,null,null,"private output"),null);
    const registry=read("services/connections/ConnectionsRegistry.qml"),mailbox=read("services/tomograph/OwnerReports.qml");
    assert.match(registry,/onTomographBrokerStatusChanged: publishTomographBrokerStatus\(\)/);
    assert.match(registry,/publishBrokerStatus\(tomographBrokerStatus\)/);
    assert.match(registry,/tomographBrokerStatus: ConnectionsBroker.status/);
    assert.match(mailbox,/readonly property var brokerStatus: _brokerStatus/);
    assert.doesNotMatch(mailbox,/Process\s*\{|Timer\s*\{|FileView\s*\{|ConnectionsBroker\.checkAvailability/);
    const git=read("widgets/GitW.qml");
    assert.match(git,/tomographJournalState: operationJournalService.reviewAvailability !== "AVAILABLE"/);
    assert.match(git,/operationJournalService.storageError \? "ERROR_REPORTED"/);
    assert.doesNotMatch(read("widgets/TomographW.qml"),/\.ensureLoaded\(|\.checkAvailability\(|\.refresh\(\)|\.save\(.*widgetGeometry/);
});
