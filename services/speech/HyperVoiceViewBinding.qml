import QtQuick
import Quickshell

// Held presentation adapter. Exactly one existing audio session is injected.
// Only the authoritative Forest owner may provide verified grants/receipts.
// This object never creates a recorder, player, request owner or history.
Scope {
    id: root
    property var audioSession: null
    property var retainedSession: null
    property var retainedOwner: null
    property var visibleLease: null
    property var retainedAcceptedV2: null
    property bool checkingAcceptedV2: false
    readonly property bool attached: visibleLease !== null
    readonly property bool occupied: retainedOwner !== null
    signal submitRequested(var owner, var request)
    signal cancelRequested(var owner, var request)

    function matches(owner, lease) {
        return occupied && attached && owner === retainedOwner && lease === visibleLease
            && retainedSession !== null && retainedSession === audioSession;
    }
    function release() {
        visibleLease = null;
        retainedAcceptedV2 = null;
        retainedOwner = null;
        retainedSession = null;
    }
    function begin(owner, lease, sessionId, treeId, authorized, verifyEffect, verifySpeechPreference) {
        if (occupied || checkingAcceptedV2 || !audioSession || audioSession.active || audioSession.blocked
                || authorized !== true || (verifyEffect!==undefined && typeof verifyEffect!=="function")
                || (verifySpeechPreference!==undefined && typeof verifySpeechPreference!=="function") || !owner || typeof owner !== "object"
                || !lease || typeof lease !== "object" || treeId !== "CHERRY")
            return false;
        retainedSession = audioSession;
        retainedOwner = owner;
        visibleLease = lease;
        const started = retainedSession.start(sessionId, treeId, true,
            verifyEffect===undefined ? undefined : function(type,token,session,tree) {
                return root.matches(owner,lease) && verifyEffect(type,token,session,tree)===true
                    && root.matches(owner,lease);
            }, verifySpeechPreference===undefined ? undefined : function(token,session,tree) {
                return root.matches(owner,lease) && verifySpeechPreference(token,session,tree)===true
                    && root.matches(owner,lease);
            });
        if (!started && retainedSession && !retainedSession.active) release();
        return started;
    }
    function command(owner, lease, action, authorized) {
        if (!matches(owner, lease) || authorized !== true) return false;
        if (action === "FINISH") return retainedSession.finishInput();
        if (["MUTE","UNMUTE","RESUME","STOP","END"].indexOf(action) < 0) return false;
        return retainedSession.control(action, true);
    }
    function revoke(owner, lease) {
        if (!matches(owner, lease)) return false;
        // Fence controls before requesting retirement. Keep original receipt route.
        visibleLease = null;
        return retainedSession.detachAudio();
    }
    function accept(owner, event) {
        if (!occupied || checkingAcceptedV2 || retainedAcceptedV2 || owner !== retainedOwner || !retainedSession) return false;
        return retainedSession.forestEvent(event);
    }
    // R8 candidate normalized acceptance, not a wire decoder. The parent
    // supplies its canonical immutable envelope and independent verifier.
    // The original audio SUBMIT object must be the exact retained effect.
    // No local commit, provider settlement, text or rearm is authorized here.
    function validAcceptedV2(request,receipt) {
        const hex=/^[0-9a-f]{32}$/;
        const fields=["version","ownerId","sessionId","epoch","correlation","operationId"];
        return !!request && !!receipt && typeof receipt==="object" && Object.isFrozen(receipt)
            && Object.keys(receipt).length===fields.length
            && fields.every(k=>Object.prototype.hasOwnProperty.call(receipt,k))
            && receipt.version===2 && typeof receipt.ownerId==="string" && hex.test(receipt.ownerId)
            && typeof receipt.sessionId==="string" && /^s_[0-9a-f]{32}$/.test(receipt.sessionId)
            && receipt.sessionId===request.session && Number.isSafeInteger(receipt.epoch) && receipt.epoch>0
            && typeof receipt.operationId==="string" && /^first-light-[0-9a-f]{32}$/.test(receipt.operationId)
            && !!receipt.correlation && typeof receipt.correlation==="object" && Object.isFrozen(receipt.correlation)
            && Object.keys(receipt.correlation).length===1
            && typeof receipt.correlation.token==="string" && hex.test(receipt.correlation.token);
    }
    function acceptOriginalV2(candidateOwner,request,receipt,verifyAccepted) {
        const session=retainedSession;
        if (!occupied || checkingAcceptedV2 || retainedAcceptedV2 || candidateOwner!==retainedOwner
                || !session || session.blocked || session.phase!=="THINKING"
                || !request || request!==session.operation || request.type!=="SUBMIT"
                || session.machine.correlation!==null || !validAcceptedV2(request,receipt)
                || typeof verifyAccepted!=="function") return false;
        checkingAcceptedV2=true;
        let ok=false;
        try { ok=verifyAccepted(candidateOwner,request,receipt)===true; }
        catch (_) {}
        finally { checkingAcceptedV2=false; }
        if (!ok || retainedOwner!==candidateOwner || retainedSession!==session
                || session.blocked || session.phase!=="THINKING" || session.operation!==request
                || session.machine.correlation!==null || retainedAcceptedV2) return false;
        const mapping=Object.freeze({request:request,receipt:receipt});
        retainedAcceptedV2=mapping;
        if (!session.forestEvent({type:"TURN_ACCEPTED",token:request.token,session:request.session,
                tree:request.tree,correlation:receipt.correlation})) {
            if(retainedAcceptedV2===mapping)retainedAcceptedV2=null;
            return false;
        }
        return true;
    }
    onAudioSessionChanged: {
        if (occupied && retainedSession !== audioSession) {
            visibleLease = null;
            if (retainedSession && retainedSession.active) retainedSession.detachAudio();
        }
    }
    Connections {
        target: root.retainedSession
        function onActiveChanged() {
            if (root.retainedSession && !root.retainedSession.active) root.release();
        }
        function onSubmitRequested(request) {
            if (root.occupied && root.attached) root.submitRequested(root.retainedOwner, request);
        }
        function onCancelTurnRequested(request) {
            if (root.occupied) root.cancelRequested(root.retainedOwner, request);
        }
    }
}
