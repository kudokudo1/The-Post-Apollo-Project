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
    property string surfaceScope: ""
    property string surfaceSession: ""
    property bool revoking: false
    property bool transitioning: false
    property bool held: false
    property bool resolvingReply: false
    property var committedPlaybackRun: null
    readonly property bool occupied: owner !== null
    readonly property bool transcriptReviewHeld: mode === "TRANSCRIBE" && manual.blocked
    readonly property string reviewedText: mode === "TRANSCRIBE" && !revoking && !held && !manual.blocked ? manual.reviewedText : ""
    // Change notification only, never a transcript or input authority.
    // Ref identity matters even when the captured text is identical.
    readonly property var reviewGeneration: reviewNotice(manual.reviewRef, manual.inserting,
        manual.blocked, manual.revoked, owner, lease, mode, surfaceScope, surfaceSession,
        revoking, held, inputService ? inputService.busy : false)
    function reviewNotice(ref,inserting,blocked,revoked,o,l,m,s,session,retiring,hold,busy) {
        return Object.freeze({});
    }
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
        committedPlaybackRun=null;
        lease=null; mode=""; surfaceScope=""; surfaceSession=""; owner=null; revoking=false;
    }
    function begin(candidateOwner,candidateLease,sessionId,treeId,requestedMode,authorized,verifyEffect,verifySpeechPreference) {
        if (occupied || held || transitioning || resolvingReply || authorized!==true || treeId!=="CHERRY"
                || (verifyEffect!==undefined && typeof verifyEffect!=="function")
                || (verifySpeechPreference!==undefined && typeof verifySpeechPreference!=="function")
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
            ? talk.begin(owner,lease,sessionId,treeId,true,verifyEffect,verifySpeechPreference)
            : manual.acquire(owner,lease,requestedMode,true);
        transitioning=false;
        if (!ok) releaseIfSettled();
        return ok;
    }
    // Unified Cherry surface routing. The mounting owner must verify the
    // current input token, surface and draft revision before EVERY gesture,
    // and call leaveSurface on surface/lease loss before publishing a new view.
    // These are audio operations only; no SEND or canonical STOP/END here.
    function routeSurface(candidateOwner,candidateLease,sessionId,surface,action,text,authorized,verifyEffect,verifySpeechPreference) {
        if (authorized!==true || resolvingReply || ["CHAT","VOICE"].indexOf(surface)<0
                || typeof sessionId!=="string" || !sessionId.trim() || sessionId.length>256
                || sessionId.indexOf("\u0000")>=0) return false;
        if (occupied && (!current(candidateOwner,candidateLease,mode)
                || surfaceScope!==surface || surfaceSession!==sessionId)) return false;
        if (action==="STOP_AUDIO") return occupied && revoke(candidateOwner,candidateLease);
        // Unified insertion must use the acknowledged editor seam below.
        if (action==="INSERT_TRANSCRIPT") return false;
        let requestedMode="", operation="";
        if (action==="TALK" && surface==="CHAT") {
            requestedMode="TALK"; operation="FINISH";
        } else if (action==="MIC") {
            requestedMode="TRANSCRIBE"; operation="LISTEN";
        } else if (action==="READ_SEEKABLE" && surface==="VOICE") {
            if (typeof text!=="string" || !text.trim() || text.length>4096
                    || text.indexOf("\u0000")>=0) return false;
            requestedMode="READ"; operation="READ_SEEKABLE";
        } else if (action==="READ" && surface==="VOICE") {
            if (typeof text!=="string" || !text.trim() || text.length>65536
                    || text.indexOf("\u0000")>=0) return false;
            requestedMode="READ"; operation="READ";
        } else return false;
        if (occupied && mode!==requestedMode) {
            // A fresh explicit gesture can change retired manual operations
            // inside one surface. Never discard an uninserted transcript or
            // steal a live TALK, capture, playback or warm worker.
            if (mode==="TALK" || requestedMode==="TALK" || reviewedText
                    || inputService.busy || speechService.busy
                    || speechService.workerOutstanding || speechService.retirementUnknown) return false;
            if (!revoke(candidateOwner,candidateLease) || occupied) return false;
        }
        if (!occupied) {
            if (!begin(candidateOwner,candidateLease,sessionId,"CHERRY",requestedMode,true,verifyEffect,verifySpeechPreference)) return false;
            surfaceScope=surface; surfaceSession=sessionId;
            if (requestedMode==="TALK") return true;
            const ok=command(candidateOwner,candidateLease,requestedMode,operation,text,true);
            if (!ok) revoke(candidateOwner,candidateLease);
            return ok;
        }
        if (requestedMode==="TRANSCRIBE" && inputService.state==="LISTENING") operation="FINISH";
        if (requestedMode==="TALK" && (talkSession.phase!=="LISTENING"
                || inputService.state!=="LISTENING")) return false;
        return command(candidateOwner,candidateLease,requestedMode,operation,text,true);
    }
    // Explicit CHAT reply playback, not conversational SEND and not VOICE
    // editor READ. Only the mounting owner may resolve an opaque reference
    // to exact authenticated committed text for the current session/lease.
    // Never use display rows, arbitrary gesture text or a provisional delta.
    // resolve must be synchronous, side-effect-free and independently verify
    // current lease, recipient, revision, original receipt and committed text.
    function speakCommittedReply(candidateOwner,candidateLease,sessionId,replyRef,resolve,authorized,verifyPlayback) {
        if (authorized!==true || held || transitioning || resolvingReply
                || !candidateOwner || typeof candidateOwner!=="object"
                || !candidateLease || typeof candidateLease!=="object"
                || typeof sessionId!=="string" || !sessionId.trim() || sessionId.length>256
                || sessionId.indexOf("\u0000")>=0
                || !replyRef || typeof replyRef!=="object" || typeof resolve!=="function"
                || (verifyPlayback!==undefined && typeof verifyPlayback!=="function")
                || !inputService || !speechService || !talkSession) return false;
        if (occupied && (!current(candidateOwner,candidateLease,"READ")
                || surfaceScope!=="CHAT" || surfaceSession!==sessionId)) return false;
        if (inputService.busy || talkSession.active || talkSession.blocked
                || speechService.busy || speechService.retirementUnknown
                || (speechService.workerOutstanding && !speechService.warm)) return false;
        const priorOwner=owner, priorLease=lease, priorMode=mode;
        let text=null;
        resolvingReply=true;
        try { text=resolve(replyRef,candidateOwner,candidateLease,sessionId); }
        catch (_) { text=null; }
        finally { resolvingReply=false; }
        if (owner!==priorOwner || lease!==priorLease || mode!==priorMode
                || held || revoking || transitioning
                || typeof text!=="string" || !text.trim() || text.length>65536
                || text.indexOf("\u0000")>=0) return false;
        if (!occupied) {
            if (!begin(candidateOwner,candidateLease,sessionId,"CHERRY","READ",true)) return false;
            surfaceScope="CHAT"; surfaceSession=sessionId;
        }
        // Acquisition can synchronously change the recipient. Recheck the
        // original mount immediately before handing text to the player.
        if (verifyPlayback!==undefined) {
            let allowed=false;
            resolvingReply=true;
            try { allowed=verifyPlayback()===true; }
            catch (_) {}
            finally { resolvingReply=false; }
            if (!allowed || !current(candidateOwner,candidateLease,"READ")
                    || surfaceScope!=="CHAT" || surfaceSession!==sessionId) {
                if (owner===candidateOwner && lease===candidateLease && mode==="READ"
                        && !revoking) revoke(candidateOwner,candidateLease);
                return false;
            }
        }
        // Retain direct reading for longer replies and existing warm workers.
        // The seekable worker owns the same physical audio slot, never a second player.
        const seekable=typeof speechService.speakSeekable==="function"
            && speechService.engineSelectionReady===true && !speechService.workerOutstanding
            && text.length<=speechService.maximumSeekableTextLength;
        const run=Object.freeze({});
        committedPlaybackRun=seekable?run:null;
        const ok=command(candidateOwner,candidateLease,"READ",seekable?"READ_SEEKABLE":"READ",text,true);
        if(!ok)committedPlaybackRun=null;
        if (!ok) revoke(candidateOwner,candidateLease);
        return ok;
    }
    function controlCommittedPlayback(candidateOwner,candidateLease,sessionId,run,action,seconds,authorized) {
        if(authorized!==true||!run||run!==committedPlaybackRun||!current(candidateOwner,candidateLease,"READ")
                ||surfaceScope!=="CHAT"||surfaceSession!==sessionId||!speechService
                ||!speechService.seekableActive||!speechService.playbackReady
                ||typeof speechService.requestPlayback!=="function")return false;
        if(action==="REWIND"||action==="FORWARD")
            return speechService.requestPlayback("SEEK",speechService.playbackPosition+(action==="REWIND"?-10:10));
        if(action==="SEEK"&&typeof seconds==="number"&&Number.isFinite(seconds))
            return speechService.requestPlayback("SEEK",seconds);
        return ["PLAY","PAUSE"].indexOf(action)>=0&&speechService.requestPlayback(action);
    }
    function reviewSurfaceTranscript(candidateOwner,candidateLease,sessionId,surface,authorized) {
        if (authorized!==true || !current(candidateOwner,candidateLease,"TRANSCRIBE")
                || surfaceScope!==surface || surfaceSession!==sessionId) return null;
        return manual.reviewSnapshot(candidateOwner,candidateLease,true);
    }
    function changeSurfaceTranscript(candidateOwner,candidateLease,sessionId,surface,ref,action,text,authorized) {
        if (authorized!==true || !current(candidateOwner,candidateLease,"TRANSCRIBE")
                || surfaceScope!==surface || surfaceSession!==sessionId) return false;
        return manual.changeReviewed(candidateOwner,candidateLease,ref,action,text,true);
    }
    // Capture is created by the current editor; the owner-supplied callback
    // must revalidate lease, surface, exact revision and source/selection
    // immediately before applying. Do not infer authority from capture data.
    function insertSurfaceTranscript(candidateOwner,candidateLease,sessionId,surface,capture,apply,authorized,expectedRef) {
        if (authorized!==true || !current(candidateOwner,candidateLease,"TRANSCRIBE")
                || surfaceScope!==surface || surfaceSession!==sessionId
                || !capture || capture.lease!==candidateLease || capture.surface!==surface
                || !Number.isSafeInteger(capture.revision) || capture.revision<0
                || typeof capture.source!=="string" || typeof apply!=="function") return false;
        return manual.insertVerified(candidateOwner,candidateLease,function(value) {
            return apply(capture,value);
        },true,expectedRef);
    }
    // View retirement is not a conversation retirement. Retain original result
    // custody even if the owner has already revoked the visible input lease.
    function leaveSurface(candidateOwner,candidateLease,surface) {
        return occupied && surfaceScope===surface && revoke(candidateOwner,candidateLease);
    }
    function current(candidateOwner,candidateLease,requestedMode) {
        return occupied && !held && !revoking && !transitioning
            && candidateOwner===owner && candidateLease===lease && requestedMode===mode;
    }
    function command(candidateOwner,candidateLease,requestedMode,action,text,authorized) {
        if (authorized!==true || resolvingReply || !current(candidateOwner,candidateLease,requestedMode)) return false;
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
    // Versioned original acceptance remains available after visible detach.
    // Settlement consumption is intentionally absent until issuer qualification.
    function acceptOriginalV2(candidateOwner,request,receipt,verifyAccepted) {
        return occupied && mode==="TALK" && candidateOwner===owner
            && talk.acceptOriginalV2(candidateOwner,request,receipt,verifyAccepted);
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
    Connections {
        target:root.speechService
        ignoreUnknownSignals:true
        function onSpeechRetired(clean) {
            if(!root.committedPlaybackRun)return;
            root.committedPlaybackRun=null;
            if(clean&&root.current(root.owner,root.lease,"READ")&&root.surfaceScope==="CHAT")
                root.revoke(root.owner,root.lease);
        }
    }
    onInputServiceChanged: if (occupied) { held=true; revoking=true; }
    onSpeechServiceChanged: if (occupied) { held=true; revoking=true; }
    onTalkSessionChanged: if (occupied) { held=true; revoking=true; }
}
