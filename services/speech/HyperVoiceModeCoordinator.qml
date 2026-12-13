import QtQuick
import Quickshell

// Sole held entry point for the three audio modes. The host must supply the
// existing physical services and verify Forest authority before every call.
// No automatic mode transfer or restart. Unknown retirement retains custody.
Scope {
    id: root
    property var inputService: null
    property var speechService: null
    property var talkSession: null
    property var owner: null
    property var lease: null
    property string mode: ""
    property bool revoking: false
    property bool transitioning: false
    property bool held: false
    readonly property bool occupied: owner !== null
    readonly property string reviewedText: mode === "TRANSCRIBE" && !revoking && !held ? manual.reviewedText : ""
    signal submitRequested(var owner, var request)
    signal cancelRequested(var owner, var request)
    signal insertRequested(var owner, var lease, string text)

    HyperVoiceViewBinding {
        id: talk
        audioSession: root.talkSession
        onSubmitRequested: (owner, request) => root.submitRequested(owner,request)
        onCancelRequested: (owner, request) => root.cancelRequested(owner,request)
        onOccupiedChanged: root.releaseIfSettled()
    }
    HyperVoiceManualModes {
        id: manual
        inputService: root.inputService
        speechService: root.speechService
        talkSession: root.talkSession
        onInsertRequested: (owner,lease,text) => root.insertRequested(owner,lease,text)
        onOccupiedChanged: root.releaseIfSettled()
    }
    function releaseIfSettled() {
        if (transitioning || held || talk.occupied || manual.occupied) return;
        if (!inputService || !speechService || !talkSession || inputService.busy
                || speechService.busy || speechService.workerOutstanding
                || speechService.retirementUnknown || talkSession.active || talkSession.blocked) return;
        lease=null; mode=""; owner=null; revoking=false;
    }
    function begin(candidateOwner,candidateLease,sessionId,treeId,requestedMode,authorized) {
        if (occupied || held || transitioning || authorized!==true || treeId!=="CHERRY"
                || !candidateOwner || typeof candidateOwner!=="object"
                || !candidateLease || typeof candidateLease!=="object"
                || typeof sessionId!=="string" || !sessionId.trim() || sessionId.length>256
                || ["TALK","TRANSCRIBE","READ"].indexOf(requestedMode)<0
                || !inputService || !speechService || !talkSession || talk.occupied || manual.occupied
                || talkSession.active || talkSession.blocked || inputService.busy || speechService.busy
                || speechService.workerOutstanding || speechService.retirementUnknown
                || talkSession.inputService!==inputService || talkSession.speechService!==speechService) return false;
        transitioning=true;
        owner=candidateOwner; lease=candidateLease; mode=requestedMode;
        const ok=requestedMode==="TALK"
            ? talk.begin(owner,lease,sessionId,treeId,true)
            : manual.acquire(owner,lease,requestedMode,true);
        transitioning=false;
        if (!ok) releaseIfSettled();
        return ok;
    }
    function current(candidateOwner,candidateLease,requestedMode) {
        return occupied && !held && !revoking && !transitioning
            && candidateOwner===owner && candidateLease===lease && requestedMode===mode;
    }
    function command(candidateOwner,candidateLease,requestedMode,action,text,authorized) {
        if (authorized!==true || !current(candidateOwner,candidateLease,requestedMode)) return false;
        return mode==="TALK" ? talk.command(owner,lease,action,true)
            : manual.command(owner,lease,action,text,true);
    }
    function edit(candidateOwner,candidateLease,text,authorized) {
        return authorized===true && current(candidateOwner,candidateLease,"TRANSCRIBE")
            && manual.edit(owner,lease,text,true);
    }
    function revoke(candidateOwner,candidateLease) {
        if (!current(candidateOwner,candidateLease,mode)) return false;
        revoking=true; transitioning=true;
        const ok=mode==="TALK" ? talk.revoke(owner,lease) : manual.revoke(owner,lease);
        transitioning=false;
        if (!ok) held=true;
        releaseIfSettled();
        return ok;
    }
    function accept(candidateOwner,event) {
        return occupied && mode==="TALK" && candidateOwner===owner && talk.accept(candidateOwner,event);
    }
    // Canonical owner only, not a view gesture. No lease required after detach;
    // the captured original owner must separately authorize this exact operation.
    function stopOriginal(candidateOwner,correlation,action,authorized) {
        if (!occupied || mode!=="TALK" || candidateOwner!==owner || authorized!==true
                || ["STOP","END"].indexOf(action)<0 || !talk.retainedSession
                || talk.retainedSession.phase!=="THINKING"
                || !talk.retainedSession.machine.correlation
                || correlation!==talk.retainedSession.machine.correlation) return false;
        return talk.retainedSession.control(action,true);
    }
    onInputServiceChanged: if (occupied) { held=true; revoking=true; }
    onSpeechServiceChanged: if (occupied) { held=true; revoking=true; }
    onTalkSessionChanged: if (occupied) { held=true; revoking=true; }
}
