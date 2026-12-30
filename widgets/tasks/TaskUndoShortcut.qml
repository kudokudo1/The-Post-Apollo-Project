import QtQuick

// One deliberate local keyboard action authorizes the latest exact reviewed
// history head. No replay, no broad writer and no empty-history request.
Item {
    id: shortcut
    visible: false
    property var provider: null
    property bool activeScope: false
    property bool cleanEditors: false
    property var pending: null
    signal feedback(string message)

    function matches(event) {
        return event.key === Qt.Key_Z
            && (event.modifiers === Qt.ControlModifier
                || event.modifiers === (Qt.ControlModifier | Qt.ShiftModifier));
    }
    function trigger(event) {
        if (!activeScope || !matches(event))
            return false;
        if (event.isAutoRepeat || pending)
            return true;
        const owner=provider;
        if (!cleanEditors || !owner || owner.ready !== true
                || typeof owner.requestRecovery !== "function"
                || typeof owner.confirmRecovery !== "function") {
            feedback("UNDO / REDO UNAVAILABLE // SAVE OR DISCARD DRAFT FIRST");
            return true;
        }
        const redo=(event.modifiers & Qt.ShiftModifier)!==0;
        const field=redo?"redo":"undo";
        const receipts=Object.values(owner.folderReceipts || {});
        // Each project receipt contains the SAME validated global history
        // counter at this exact authority revision/digest. Never request an
        // empty review: that host refusal closes the write session.
        if (!receipts.length || !receipts.every(r=>r.revision===owner.revision
                && r.digest===owner.digest && Number.isInteger(r[field])
                && r[field]>0 && r[field]===receipts[0][field])) {
            feedback(redo?"NO REDO AVAILABLE":"NO UNDO AVAILABLE");
            return true;
        }
        const method=redo?"redoShared":"undoShared";
        pending={owner:owner,revision:owner.revision,digest:owner.digest,method:method};
        if (!owner.requestRecovery(method)) {
            pending=null;
            feedback("RECOVERY NOT ADMITTED");
        }
        return true;
    }
    onProviderChanged: pending=null
    onActiveScopeChanged: if (!activeScope) pending=null
    Connections {
        target: shortcut.provider
        ignoreUnknownSignals: true
        function onReviewCompleted(review) {
            const p=shortcut.pending;
            shortcut.pending=null;
            if (!p) return;
            if (!shortcut.activeScope || !shortcut.cleanEditors
                    || p.owner!==shortcut.provider || !p.owner.ready
                    || !review || review.scope!=="ALL_LOCAL_TASKS"
                    || review.method!==p.method || review.revision!==p.revision
                    || review.digest!==p.digest || p.owner.revision!==p.revision
                    || p.owner.digest!==p.digest || review.writeReady!==false
                    || !/^[0-9a-f]{64}$/.test(review.targetDigest)) {
                shortcut.feedback("RECOVERY NOT CONFIRMED");
                return;
            }
            // The existing transport checks the exact prior review and its
            // targetDigest; this does not bypass its transaction admission.
            if (!p.owner.confirmRecovery({surface:"RECOVERY",method:p.method,
                    revision:p.revision,digest:p.digest,
                    args:{confirmed:true,targetDigest:review.targetDigest}}))
                shortcut.feedback("RECOVERY NOT ADMITTED");
        }
        function onSnapshotChanged() {
            if (shortcut.pending && shortcut.provider.snapshot
                    && ["error","unsupported"].includes(shortcut.provider.snapshot.state)) {
                shortcut.pending=null;
                shortcut.feedback("RECOVERY NOT VERIFIED");
            }
        }
    }
}
