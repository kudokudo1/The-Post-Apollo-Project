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
        retainedOwner = null;
        retainedSession = null;
    }
    function begin(owner, lease, sessionId, treeId, authorized, verifyEffect) {
        if (occupied || !audioSession || audioSession.active || audioSession.blocked
                || authorized !== true || (verifyEffect!==undefined && typeof verifyEffect!=="function") || !owner || typeof owner !== "object"
                || !lease || typeof lease !== "object" || treeId !== "CHERRY")
            return false;
        retainedSession = audioSession;
        retainedOwner = owner;
        visibleLease = lease;
        const started = retainedSession.start(sessionId, treeId, true,
            verifyEffect===undefined ? undefined : function(type,token,session,tree) {
                return root.matches(owner,lease) && verifyEffect(type,token,session,tree)===true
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
        if (!occupied || owner !== retainedOwner || !retainedSession) return false;
        return retainedSession.forestEvent(event);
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
