import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/hypervoice" as Audio
import "services/speech" as Speech

// Held integration witness: actual controls, coordinator and input consumer.
// The host below supplies synthetic grants, never real Forest authorization.
ShellRoot {
    id: fixture
    property var originalOwner: Object.freeze({id:"owner"})
    property var leaseA: Object.freeze({id:"A"})
    property var leaseB: Object.freeze({id:"B"})
    property var leaseC: Object.freeze({id:"C"})
    property var currentLease: leaseA
    property string currentMode: "TALK"
    property bool verified: false
    property bool lastAccepted: false
    property int submits: 0
    property var originalRequest: null
    property int inserts: 0
    property string composer: ""
    property string readText: "synthetic reader text"

    QtObject {
        id: broker
        property bool ready: true
        signal partial(int id,string text)
        signal finished(int id)
        signal retired(int id)
        signal failed(int id)
        function acquire(id) { return true; }
        function stop(id) { return true; }
        function cancel(id) {}
    }
    Speech.HyperVoiceInputService { id: input; microphoneHost: broker }
    QtObject {
        id: player
        property bool busy: false
        property bool warm: false
        property bool workerOutstanding: false
        property bool retirementUnknown: false
        property int reads: 0
        property string lastRead: ""
        signal speechCompleted()
        signal speechFailed(string reason)
        signal speechRetired(bool clean)
        function speak(text) { lastRead=text; reads++; busy=true; warm=false; workerOutstanding=true; return true; }
        function endSession() { busy=true; warm=false; return true; }
        function retire() { busy=false; warm=false; workerOutstanding=false; speechRetired(true); }
    }
    Speech.HyperVoiceSession {
        id: session
        inputService: input
        speechService: player
    }
    Speech.HyperVoiceModeCoordinator {
        id: coordinator
        inputService: input
        speechService: player
        talkSession: session
        onSubmitRequested: (owner,request) => {
            if (owner===fixture.originalOwner) {
                fixture.submits++; fixture.originalRequest=request;
            }
        }
        onInsertRequested: (owner,lease,text) => {
            if (owner===fixture.originalOwner && lease===fixture.currentLease
                    && fixture.verified && fixture.currentMode==="TRANSCRIBE") {
                fixture.inserts++; fixture.composer+=text;
            }
        }
    }
    Window {
        width: 440; height: 200; visible: true
        Audio.CherryAudioModeControls {
            id: controls
            width: parent.width
            mode: fixture.currentMode
            viewLease: fixture.currentLease
            controlSnapshot: fixture.snapshot()
            onActionRequested: (lease,mode,action) => {
                fixture.lastAccepted=fixture.route(lease,mode,action);
            }
        }
    }
    function snapshot() {
        const actions=[];
        const owns=coordinator.current(originalOwner,currentLease,currentMode);
        if (verified && !coordinator.held && !coordinator.revoking) {
            if (!coordinator.occupied) {
                if (currentMode==="TALK") actions.push("START");
                if (currentMode==="TRANSCRIBE") actions.push("LISTEN");
                if (currentMode==="READ") actions.push("READ");
            } else if (owns && currentMode==="TALK") {
                if (session.phase==="LISTENING" && input.state==="LISTENING") actions.push("FINISH");
                actions.push("STOP","END");
            } else if (owns && currentMode==="TRANSCRIBE") {
                if (input.state==="LISTENING") actions.push("FINISH");
                if (coordinator.reviewedText && !input.busy) actions.push("INSERT");
                actions.push("CANCEL");
            } else if (owns && currentMode==="READ") actions.push("STOP");
        }
        return {lease:currentLease,mode:currentMode,verified:verified,
            status:coordinator.occupied?"OCCUPIED":"READY",allowed:actions};
    }
    function route(lease,mode,action) {
        if (!verified || lease!==currentLease || mode!==currentMode
                || snapshot().allowed.indexOf(action)<0) return false;
        if (!coordinator.occupied) {
            if (!coordinator.begin(originalOwner,lease,"fixture-session","CHERRY",mode,true)) return false;
            if (mode==="TALK") return action==="START";
        }
        return coordinator.command(originalOwner,lease,mode,action,readText,true);
    }
    function check(ok,msg) { if (!ok) throw Error(msg); }
    function gesture(action) {
        lastAccepted=false;
        check(controls.request(action,currentLease,currentMode) && lastAccepted,"gesture "+action);
    }
    Timer {
        interval:100; running:true; repeat:false
        onTriggered: {
            try {
                check(!controls.request("START",leaseA,"TALK"),"default held");
                verified=true;
                gesture("START");
                gesture("FINISH");
                broker.partial(input.epoch,"hello"); broker.finished(input.epoch);
                check(submits===0,"wait mic retirement");
                broker.retired(input.epoch);
                check(submits===1 && session.phase==="THINKING","one original submit");
                const req=originalRequest;
                const corr=Object.freeze({token:"fixture-original"});
                check(coordinator.accept(originalOwner,{type:"TURN_ACCEPTED",token:req.token,session:req.session,tree:req.tree,correlation:corr}),"original accepted");
                check(coordinator.revoke(originalOwner,leaseA),"detach A");
                currentMode="TRANSCRIBE"; currentLease=leaseB;
                check(!controls.request("LISTEN",leaseB,"TRANSCRIBE"),"pending original excludes input");
                check(coordinator.accept(originalOwner,{type:"TURN_RESULT",token:req.token,session:req.session,tree:req.tree,correlation:corr,settled:true,outcome:"COMMITTED",text:"reply",nextTurnAllowed:true}),"late settled original");
                check(!coordinator.occupied && player.reads===0,"no speech or restart after detach");
                gesture("LISTEN");
                gesture("FINISH");
                broker.partial(input.epoch,"draft"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(coordinator.reviewedText==="draft" && submits===1,"review only");
                check(coordinator.edit(originalOwner,leaseB,"reviewed",true),"edit");
                gesture("INSERT");
                check(inserts===1 && composer==="reviewed" && submits===1,"insert not send");
                check(!controls.request("INSERT",leaseB,"TRANSCRIBE"),"no duplicate insert");
                check(coordinator.revoke(originalOwner,leaseB),"retire manual");
                currentMode="READ"; currentLease=leaseC;
                check(!controls.request("READ",leaseB,"READ"),"stale lease");
                gesture("READ");
                gesture("STOP");
                check(coordinator.revoke(originalOwner,leaseC),"retire reader");
                check(coordinator.occupied,"wait player");
                player.retire();
                check(!coordinator.occupied && player.reads===1 && submits===1,"all retired");
                // The revised UI uses CHAT / VOICE, not three navigation modes.
                const leaseD=Object.freeze({id:"D"});
                currentLease=leaseD; currentMode="TRANSCRIBE";
                function routeSurface(surface,action,text,authorized) {
                    return coordinator.routeSurface(originalOwner,leaseD,"fixture-session",surface,action,text,authorized);
                }
                check(!routeSurface("VOICE","TALK","",true)
                    && !routeSurface("VOICE","SEND","text",true)
                    && !routeSurface("CHAT","READ","text",true)
                    && !routeSurface("HISTORY","MIC","",true)
                    && !routeSurface("CHAT","MIC","",false)
                    && !coordinator.occupied,"wrong surface and held gestures denied");
                check(routeSurface("VOICE","MIC","",true),"VOICE mic starts");
                check(!routeSurface("CHAT","MIC","",true)
                    && !routeSurface("VOICE","READ","text",true),"no stale surface or read during capture");
                check(routeSurface("VOICE","MIC","",true),"VOICE second mic finishes");
                broker.partial(input.epoch,"voice draft"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(coordinator.reviewedText==="voice draft"
                    && !routeSurface("VOICE","READ","text",true),"do not discard reviewed text");
                const staleCapture=Object.freeze({lease:leaseD,surface:"VOICE",revision:1,source:"old",from:3,to:3});
                const exactCapture=Object.freeze({lease:leaseD,surface:"VOICE",revision:2,source:"reviewed",from:8,to:8});
                const forgedCapture=Object.freeze({lease:leaseB,surface:"VOICE",revision:2,source:"reviewed",from:8,to:8});
                function applyCapture(capture,value) {
                    if (capture!==exactCapture || composer!==capture.source) return false;
                    check(!coordinator.insertSurfaceTranscript(originalOwner,leaseD,"fixture-session","VOICE",capture,applyCapture,true),"reentrant insertion refused");
                    composer+=value; inserts++; return true;
                }
                function insertCapture(capture,authorized) {
                    return coordinator.insertSurfaceTranscript(originalOwner,leaseD,"fixture-session","VOICE",capture,applyCapture,authorized);
                }
                check(!routeSurface("VOICE","INSERT_TRANSCRIPT","",true)
                    && !insertCapture(forgedCapture,true) && !insertCapture(exactCapture,false)
                    && !insertCapture(staleCapture,true)
                    && coordinator.reviewedText==="voice draft" && inserts===1,"stale or unacknowledged insert preserves transcript");
                check(insertCapture(exactCapture,true) && !insertCapture(exactCapture,true)
                    && coordinator.reviewedText==="" && inserts===2 && composer==="reviewedvoice draft" && submits===1,"VOICE inserts once, never sends");
                check(routeSurface("VOICE","READ","edited exact voice text",true)
                    && player.lastRead==="edited exact voice text","same surface reads exact editor text");
                check(!routeSurface("VOICE","MIC","",true),"no capture while speaking");
                check(routeSurface("VOICE","STOP_AUDIO","",true),"VOICE stop only audio");
                check(!routeSurface("CHAT","TALK","",true),"wait physical retirement");
                player.retire();
                check(!coordinator.occupied,"voice retired");
                check(routeSurface("CHAT","TALK","",true),"CHAT talk starts");
                check(routeSurface("CHAT","TALK","",true),"CHAT talk finishes");
                broker.partial(input.epoch,"chat utterance"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(submits===2 && session.phase==="THINKING","CHAT sends once after capture retirement");
                const req2=originalRequest;
                const corr2=Object.freeze({token:"fixture-second"});
                check(coordinator.accept(originalOwner,{type:"TURN_ACCEPTED",token:req2.token,session:req2.session,tree:req2.tree,correlation:corr2}),"accept original CHAT request");
                check(coordinator.leaveSurface(originalOwner,leaseD,"CHAT"),"surface loss retires audio only");
                check(!routeSurface("VOICE","MIC","",true),"pending original keeps audio occupied");
                check(coordinator.accept(originalOwner,{type:"TURN_RESULT",token:req2.token,session:req2.session,tree:req2.tree,correlation:corr2,settled:true,outcome:"COMMITTED",text:"late reply",nextTurnAllowed:true}),"original settles after surface loss");
                check(!coordinator.occupied && player.reads===2 && submits===2,"no late speech or automatic rearm");
                // An explicit CHAT replay must resolve a canonical reference,
                // never play draft/gesture text or a projection by itself.
                const replyRef=Object.freeze({id:"fixture-committed"});
                const projectionOnly=Object.freeze({id:"fixture-projection"});
                let resolveCalls=0;
                function resolveReply(ref,o,l,s) {
                    resolveCalls++;
                    if(ref!==replyRef || o!==originalOwner || l!==leaseD || s!=="fixture-session") return null;
                    check(!routeSurface("CHAT","MIC","",true),"no reentrant capture during resolution");
                    return "exact authenticated fixture reply";
                }
                function replay(ref,l,authorized) {
                    return coordinator.speakCommittedReply(originalOwner,l,"fixture-session",ref,resolveReply,authorized);
                }
                check(!routeSurface("CHAT","SPEAK_REPLY","untrusted draft",true)
                    && !replay(replyRef,leaseD,false) && resolveCalls===0,"no raw or held playback");
                check(!replay(projectionOnly,leaseD,true) && !replay(replyRef,leaseB,true)
                    && !coordinator.occupied && player.reads===2,"projection and stale lease refuse");
                check(replay(replyRef,leaseD,true) && player.lastRead==="exact authenticated fixture reply"
                    && player.reads===3 && submits===2 && coordinator.surfaceScope==="CHAT","exact reply playback only");
                check(!replay(replyRef,leaseD,true) && !routeSurface("VOICE","READ","other",true)
                    && !routeSurface("CHAT","TALK","",true),"exclusive speech");
                check(routeSurface("CHAT","STOP_AUDIO","",true) && coordinator.occupied,"stop waits original playback retirement");
                player.retire();
                check(!coordinator.occupied && submits===2,"no model send or automatic listening");
                check(routeSurface("VOICE","MIC","",true),"fresh manual capture");
                check(routeSurface("VOICE","MIC","",true),"finish manual capture");
                broker.partial(input.epoch,"retain me"); broker.finished(input.epoch); broker.retired(input.epoch);
                check(!coordinator.insertSurfaceTranscript(originalOwner,leaseD,"fixture-session","VOICE",exactCapture,function(c,v){throw Error("uncertain editor write");},true),"uncertain insert held");
                check(!insertCapture(exactCapture,true) && coordinator.occupied && coordinator.transcriptReviewHeld
                    && !coordinator.reviewedText
                    && coordinator.reviewSurfaceTranscript(originalOwner,leaseD,"fixture-session","VOICE",true)===null
                    && !routeSurface("VOICE","MIC","",true),"no exposure or retry after uncertain write");
                console.log("CHERRY_AUDIO_INTEGRATION_PASS"); Qt.quit();
            } catch(e) { console.error("CHERRY_AUDIO_INTEGRATION_FAIL "+e.message); Qt.exit(1); }
        }
    }
}
