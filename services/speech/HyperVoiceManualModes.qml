import QtQuick
import Quickshell

// Held adapter for manual audio modes. Inject existing services only.
// Host must own the exclusive audio lease and revalidate every gesture.
// No direct Forest dispatch, clipboard polling or persistent transcript store.
Scope {
    id: root
    property var inputService: null
    property var speechService: null
    property var talkSession: null
    property var owner: null
    property var lease: null
    property var lockedInput: null
    property var lockedSpeech: null
    property string mode: ""
    property string reviewedText: ""
    // Identity changes with reviewed content; copying text is not custody.
    readonly property var reviewRef: reviewedText ? Object.freeze({text:reviewedText}) : null
    property int captureEpoch: -1
    property bool revoked: false
    property bool blocked: false
    property bool inserting: false
    readonly property bool occupied: owner !== null
    signal insertRequested(var owner, var lease, string text)

    function current(candidateOwner, candidateLease) {
        return occupied && !revoked && !blocked && !inserting && owner === candidateOwner
            && lease === candidateLease && lockedInput === inputService
            && lockedSpeech === speechService && talkSession && !talkSession.active
            && !talkSession.blocked;
    }
    function acquire(candidateOwner, candidateLease, requestedMode, authorized) {
        if (occupied || blocked || authorized !== true || !candidateOwner
                || typeof candidateOwner !== "object" || !candidateLease
                || typeof candidateLease !== "object" || ["READ","TRANSCRIBE"].indexOf(requestedMode)<0
                || !inputService || !speechService || !talkSession || talkSession.active
                || talkSession.blocked || inputService.busy || speechService.busy
                || speechService.workerOutstanding || speechService.retirementUnknown) return false;
        lockedInput=inputService; lockedSpeech=speechService;
        owner=candidateOwner; lease=candidateLease; mode=requestedMode;
        revoked=false; reviewedText=""; captureEpoch=-1;
        return true;
    }
    function releaseIfSettled() {
        if (!revoked || blocked || !lockedInput || !lockedSpeech
                || lockedInput.busy || lockedSpeech.busy || lockedSpeech.workerOutstanding
                || lockedSpeech.retirementUnknown) return false;
        reviewedText=""; captureEpoch=-1; mode=""; lease=null;
        owner=null; lockedInput=null; lockedSpeech=null; revoked=false;
        return true;
    }
    function revoke(candidateOwner,candidateLease) {
        if (!occupied || revoked || candidateOwner!==owner || candidateLease!==lease) return false;
        revoked=true; reviewedText="";
        if (lockedInput && lockedInput.busy) lockedInput.cancel();
        if (lockedSpeech && (lockedSpeech.busy || lockedSpeech.warm)) lockedSpeech.endSession();
        releaseIfSettled();
        return true;
    }
    function command(candidateOwner,candidateLease,action,text,authorized) {
        if (authorized!==true || !current(candidateOwner,candidateLease)) return false;
        if (mode==="READ") {
            if (action==="STOP") return lockedSpeech.endSession();
            if (action==="READ_SEEKABLE") {
                if (lockedInput.busy || lockedSpeech.busy || lockedSpeech.workerOutstanding
                        || lockedSpeech.retirementUnknown || typeof lockedSpeech.speakSeekable!=="function")
                    return false;
                return lockedSpeech.speakSeekable(text);
            }
            if (action!=="READ" || lockedInput.busy || lockedSpeech.busy
                    || lockedSpeech.retirementUnknown || (lockedSpeech.workerOutstanding&&!lockedSpeech.warm)
                    || typeof text!=="string" || !text.trim() || text.length>65536
                    || text.indexOf("\u0000")>=0) return false;
            return lockedSpeech.speak(text);
        }
        if (action==="LISTEN") {
            if (!lockedInput.available || lockedSpeech.busy || lockedSpeech.workerOutstanding
                    || lockedSpeech.retirementUnknown || reviewedText) return false;
            captureEpoch=lockedInput.epoch+1;
            return lockedInput.listen();
        }
        if (action==="FINISH") return captureEpoch===lockedInput.epoch && lockedInput.finish();
        if (action==="CANCEL") {
            reviewedText="";
            return lockedInput.busy ? lockedInput.cancel() : true;
        }
        if (action==="INSERT" && !lockedInput.busy && reviewedText) {
            const value=reviewedText;
            reviewedText="";
            insertRequested(owner,lease,value);
            return true;
        }
        return false;
    }
    // A synchronous owner/editor acknowledgement is required for unified
    // Cherry insertion. A definite rejection preserves the reviewed text.
    // An exception is ambiguous: never automatically retry a possible write.
    function insertVerified(candidateOwner,candidateLease,apply,authorized,expectedRef) {
        if (authorized!==true || !current(candidateOwner,candidateLease)
                || mode!=="TRANSCRIBE" || lockedInput.busy || !reviewedText
                || typeof apply!=="function" || (expectedRef!==undefined && expectedRef!==reviewRef)) return false;
        const value=reviewedText;
        inserting=true;
        let applied=false;
        try { applied=apply(value); }
        catch (_) {
            if (owner===candidateOwner && lease===candidateLease) blocked=true;
        }
        inserting=false;
        if (applied===true && owner===candidateOwner && lease===candidateLease
                && !revoked && reviewedText===value) reviewedText="";
        else if (applied!==true && applied!==false
                && owner===candidateOwner && lease===candidateLease) blocked=true;
        return applied===true;
    }
    function reviewSnapshot(candidateOwner,candidateLease,authorized) {
        if (authorized!==true || !current(candidateOwner,candidateLease)
                || mode!=="TRANSCRIBE" || lockedInput.busy || !reviewRef) return null;
        return reviewRef;
    }
    function changeReviewed(candidateOwner,candidateLease,ref,action,text,authorized) {
        const exact=reviewSnapshot(candidateOwner,candidateLease,authorized);
        if (!exact || ref!==exact) return false;
        if (action==="CLEAR_TRANSCRIPT") {
            reviewedText="";
            return true;
        }
        if (action!=="EDIT_TRANSCRIPT" || typeof text!=="string" || !text.trim()
                || text.length>4096 || text.indexOf("\u0000")>=0) return false;
        reviewedText=text;
        return true;
    }
    function edit(candidateOwner,candidateLease,text,authorized) {
        if (authorized!==true || !current(candidateOwner,candidateLease) || mode!=="TRANSCRIBE"
                || lockedInput.busy || typeof text!=="string" || text.length>4096
                || text.indexOf("\u0000")>=0) return false;
        reviewedText=text; return true;
    }
    onInputServiceChanged: if (occupied && lockedInput!==inputService) revoke(owner,lease)
    onSpeechServiceChanged: if (occupied && lockedSpeech!==speechService) revoke(owner,lease)
    Connections {
        target: root.lockedInput
        function onTranscriptReady(text) {
            if (root.occupied && !root.revoked && root.mode==="TRANSCRIBE"
                    && root.lockedInput.epoch===root.captureEpoch && !root.lockedInput.busy)
                root.reviewedText=text;
        }
        function onInputRetired() { root.releaseIfSettled(); }
    }
    Connections {
        target: root.lockedSpeech
        function onSpeechRetired(clean) {
            if (!clean) root.blocked=true;
            root.releaseIfSettled();
        }
    }
}
