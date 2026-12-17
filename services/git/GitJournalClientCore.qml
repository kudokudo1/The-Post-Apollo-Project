import QtQuick
import Quickshell
import "GitJournalOwnerLease.js" as Custody

// Shared, one-shot composition. The production wrapper fixes an inline
// component. Only disposable tests supply a private transport component.
Scope {
    id: client

    required property Component writerComponent
    required property string writerKind
    property string repositoryPath: ""
    property int selectionEpoch: 0
    readonly property bool loadRequested: isInline() && authority.instance.loadRequested
    readonly property string storageError: authority.holdReason || authority.error
        || (isInline() ? authority.instance.storageError : "")
    readonly property var lastMutationProfile: isInline()
        ? authority.instance.lastMutationProfile : authority.metrics.profile
    readonly property int lastPersistSerializationMs: isInline()
        ? authority.instance.lastPersistSerializationMs : authority.metrics.encodeMs
    readonly property int lastPersistWriteMs: isInline()
        ? authority.instance.lastPersistWriteMs : authority.metrics.writeMs
    readonly property string reviewAvailability: isInline() ? "AVAILABLE"
        : "HISTORY HELD // OWNER DOES NOT SERVE HISTORY"

    signal journalReceipt(var receipt)
    signal operationStarted(string operationId, var record)
    signal operationFinished(string operationId, bool success, var record)

    QtObject {
        id: authority
        readonly property var custody: Custody.create()
        property var lease: null
        property var instance: null
        property var metrics: ({profile: {}, encodeMs: 0, writeMs: 0})
        property string error: ""
        property string holdReason: ""
        property double nextReceiptId: 0
        property var queued: null
        property var activeSync: null
        readonly property var undoReview: new WeakMap()
        readonly property var deliveredUndoReceipts: new WeakMap()
        property var undo: null
    }

    Component.onCompleted: {
        const mode = writerKind;
        const factory = writerComponent;
        if (!factory)
            return;
        authority.lease = Custody.claim(authority.custody, mode);
        if (!authority.lease)
            return;
        // Never watch or reapply caller properties after selecting ownership.
        // Failed instantiation holds this grant; a second owner cannot win.
        authority.instance = factory.createObject(client);
        if (!authority.instance)
            markWriteUncertain();
    }

    function isInline() {
        return !!authority.instance && !!authority.lease && authority.lease.kind === "INLINE";
    }

    function holdsExternal() {
        return !!authority.lease && authority.lease.kind === "WORKER";
    }

    Connections {
        target: authority.instance
        ignoreUnknownSignals: true
        function onOperationStarted(operationId, record) {
            if (client.isInline()) client.operationStarted(operationId, record);
        }
        function onOperationFinished(operationId, success, record) {
            if (client.isInline()) client.operationFinished(operationId, success, record);
        }
        function onExternalJournalReceipt(receipt) {
            client.finishExternalJournalRequest(receipt);
        }
        function onJournalTransportLost() {
            client.holdExternalWriter("JOURNAL WRITER CONNECTION LOST");
        }
    }

    Timer {
        id: receiptTimeout
        interval: 5000
        onTriggered: client.holdExternalWriter("JOURNAL WRITER RECEIPT TIMED OUT")
    }

    function ensureLoaded() {
        // Opening existing data may run the existing migration/repair write.
        // It must be owned just like an explicit mutation.
        if (!isInline()) {
            authority.error = reviewAvailability;
            return false;
        }
        if (!Custody.owns(authority.custody, authority.lease))
            return false;
        try {
            const ready = authority.instance.ensureLoaded();
            if (!ready && authority.instance.storageError)
                markWriteUncertain();
            return ready;
        } catch (_) {
            markWriteUncertain();
            return false;
        }
    }

    function reviewRows() {
        return isInline() ? authority.instance.reviewRows() : [];
    }

    function reviewRecordAt(sourceIndex, expectedId) {
        return isInline() ? authority.instance.reviewRecordAt(sourceIndex, expectedId) : null;
    }

    function reviewUndoSelectionAt(sourceIndex, expectedId) {
        const record = reviewRecordAt(sourceIndex, expectedId);
        if (!record)
            return null;
        const selection = Object.freeze({sourceIndex: sourceIndex, id: expectedId,
            repository: repositoryPath, epoch: selectionEpoch});
        authority.undoReview.set(selection, record);
        return {record: record, selection: selection};
    }

    function acquireUndoAdmission(selection) {
        // A worker has not been qualified for selected recovery evidence or
        // original-plus-terminal markers. It must never fall back inline.
        if (!isInline() || !Custody.owns(authority.custody, authority.lease)
                || authority.undo || authority.queued || authority.activeSync
                || authority.custody.reservation || Object.keys(authority.custody.active).length) {
            authority.error = "UNDO JOURNAL OWNER IS UNAVAILABLE OR BUSY";
            return null;
        }
        const record = selection && authority.undoReview.get(selection);
        if (!record || selection.repository !== repositoryPath || selection.epoch !== selectionEpoch
                || reviewRecordAt(selection.sourceIndex, selection.id) !== record
                || record.status !== "COMPLETE" || record.undoState === "UNDONE"
                || !authority.instance.isUniqueRetainedUndoRecord(record, true)) {
            authority.error = "UNDO SELECTION STALE, AMBIGUOUS OR WOULD BE EVICTED";
            return null;
        }
        const admission = Object.freeze({repository: selection.repository, epoch: selection.epoch,
            originalId: selection.id});
        authority.undo = {admission: admission, record: record, undoId: "", phase: "ADMITTED", beforeReceiptObserved: false};
        authority.error = "";
        return {admission: admission, record: record};
    }

    function undoAdmissionCurrent(admission) {
        const running = authority.undo;
        return !!running && running.admission === admission
            && Custody.owns(authority.custody, authority.lease)
            && admission.repository === repositoryPath && admission.epoch === selectionEpoch
            && authority.instance.isUniqueRetainedUndoRecord(running.record, !running.undoId);
    }

    function releaseUndoAdmission(admission) {
        const running = authority.undo;
        if (running && running.admission === admission && running.phase === "ADMITTED")
            authority.undo = null;
    }

    function requestSelectedUndoJournal(phase, admission, undoId, snapshot, metadata, detail, succeeded) {
        const running = authority.undo;
        const starting = phase === "BEFORE";
        if (!isInline() || !Custody.owns(authority.custody, authority.lease)
                || !running || running.admission !== admission || authority.queued
                || !snapshot || snapshot.repository !== admission.repository
                || (starting ? (running.phase !== "ADMITTED" || !!undoId)
                    : (!undoId || running.undoId !== undoId
                        || (phase === "AFTER" ? running.phase !== "DISPATCHED"
                            : (phase !== "CANCEL" || running.phase !== "BEFORE_SAVED"))))
                || authority.nextReceiptId >= Number.MAX_SAFE_INTEGER)
            return null;
        const ticket = Object.freeze({requestId: ++authority.nextReceiptId, phase: phase,
            action: "undo-selected", repository: admission.repository, epoch: admission.epoch,
            operationId: String(undoId || "")});
        authority.queued = {ticket: ticket};
        Qt.callLater(function() {
            if (!authority.queued || authority.queued.ticket !== ticket)
                return;
            authority.queued.dispatched = true;
            let id = ticket.operationId;
            let saved = false;
            if (starting) {
                id = client.beginSelectedUndo(ticket, admission, snapshot, metadata);
                saved = !!id;
            } else if (phase === "CANCEL") {
                saved = client.cancelSelectedUndo(ticket, admission, id, snapshot, detail);
            } else {
                saved = client.finishSelectedUndo(ticket, admission, id, snapshot, detail, succeeded === true);
            }
            client.emitSyncReceipt(ticket, id, saved,
                client.storageError || (starting ? "UNDO BEFORE NOT SAVED" : "UNDO TERMINAL NOT SAVED"));
        });
        return ticket;
    }

    function consumeSelectedUndoReceipt(ticket, receipt) {
        if (!ticket || !receipt || authority.deliveredUndoReceipts.get(receipt) !== ticket)
            return false;
        authority.deliveredUndoReceipts.delete(receipt);
        const running = authority.undo;
        if (ticket.phase === "BEFORE" && receipt.acknowledged && running
                && running.phase === "BEFORE_SAVED" && running.undoId === receipt.operationId)
            running.beforeReceiptObserved = true;
        return true;
    }

    function beginSelectedUndo(ticket, admission, snapshot, metadata) {
        const running = authority.undo;
        if (!activeUndoJournalTicket(ticket, "BEFORE")
                || !undoAdmissionCurrent(admission) || running.phase !== "ADMITTED"
                || !snapshot || snapshot.repository !== admission.repository
                || !metadata || metadata.originalOperationId !== admission.originalId
                || metadata.originalKind !== running.record.kind)
            return "";
        running.phase = "STARTING";
        const undoId = beginForOwner("UNDO/" + String(running.record.kind || ""), snapshot, metadata, authority.queued, admission);
        running.phase = undoId ? "BEFORE_SAVED" : "ADMITTED";
        if (undoId)
            running.undoId = undoId;
        return undoId;
    }

    function activeUndoJournalTicket(ticket, phase) {
        return !!ticket && !!authority.queued && authority.queued.ticket === ticket
            && authority.queued.dispatched === true && !authority.queued.receiptReady
            && ticket.action === "undo-selected" && ticket.phase === phase;
    }

    function authorizeSelectedUndoDispatch(admission, undoId) {
        const running = authority.undo;
        if (!undoAdmissionCurrent(admission) || running.phase !== "BEFORE_SAVED"
                || !running.beforeReceiptObserved || !undoId || running.undoId !== undoId)
            return false;
        running.phase = "DISPATCHED";
        return true;
    }

    function cancelSelectedUndo(ticket, admission, undoId, snapshot, detail) {
        const running = authority.undo;
        if (!activeUndoJournalTicket(ticket, "CANCEL")
                || !running || running.admission !== admission || running.phase !== "BEFORE_SAVED"
                || !undoId || running.undoId !== undoId || !snapshot || snapshot.repository !== admission.repository)
            return false;
        running.phase = "CLOSING";
        const saved = finishOperation(undoId, snapshot, detail, false, admission);
        if (saved)
            authority.undo = null;
        return saved;
    }

    function finishSelectedUndo(ticket, admission, undoId, snapshot, detail, succeeded) {
        const running = authority.undo;
        if (!activeUndoJournalTicket(ticket, "AFTER")
                || !running || running.admission !== admission || running.phase !== "DISPATCHED"
                || !undoId || running.undoId !== undoId || !snapshot || snapshot.repository !== admission.repository)
            return false;
        if (!authority.instance.isUniqueRetainedUndoRecord(running.record, false)) {
            markWriteUncertain();
            return false;
        }
        running.phase = "CLOSING";
        if (!finishOperation(undoId, snapshot, detail, succeeded, admission))
            return false;
        running.phase = "TERMINAL_SAVED";
        // The original marker is never attempted after a failed terminal
        // acknowledgement, and both saves use this same held writer.
        if (!markSelectedUndoResult(admission, undoId, succeeded, detail)) {
            markWriteUncertain();
            return false;
        }
        authority.undo = null;
        return true;
    }

    function recordById(operationId) {
        return String(operationId || "") && ensureLoaded()
            ? authority.instance.recordById(operationId) : null;
    }

    function markWriteUncertain() {
        Custody.markUncertain(authority.custody, authority.lease);
        if (!authority.instance || !isInline() || !authority.instance.storageError)
            authority.error = "JOURNAL OWNER WRITE OUTCOME UNKNOWN";
    }

    // Pull, Fetch, Track/Checkout and Push share this receipt seam. Production still uses the
    // same native inline save. A selected fixture transport is exclusive:
    // tickets and replies cannot reach or fall back to the inline owner.
    // Fix the ticket before either its work or its reply runs.
    function journalKindForAction(action) {
        switch (action) {
        case "pull": return "CONTROL/PULL";
        case "fetch": return "CONTROL/FETCH";
        case "track-checkout": return "CONTROL/TRACK-CHECKOUT";
        case "push": return "CONTROL/PUSH";
        case "branch-create": return "BRANCH_WORKSPACE/CREATE";
        case "commit-create":
        case "commit-amend": return "CHANGES/COMMIT";
        case "stash-create": return "CHANGES/STASH";
        default: return "";
        }
    }

    function requestBranchCreateJournal(phase, repository, epoch, operationId, snapshot, metadata, detail, succeeded) {
        return requestSyncJournal(phase, "branch-create", repository, epoch, operationId,
            snapshot, metadata, detail, succeeded);
    }

    function requestCommitCreateJournal(phase, repository, epoch, operationId, snapshot, metadata, detail, succeeded) {
        return requestSyncJournal(phase, "commit-create", repository, epoch, operationId,
            snapshot, metadata, detail, succeeded);
    }

    function requestCommitAmendJournal(phase, repository, epoch, operationId, snapshot, metadata, detail, succeeded) {
        return requestSyncJournal(phase, "commit-amend", repository, epoch, operationId,
            snapshot, metadata, detail, succeeded);
    }

    function requestStashCreateJournal(phase, repository, epoch, operationId, snapshot, metadata, detail, succeeded) {
        return requestSyncJournal(phase, "stash-create", repository, epoch, operationId,
            snapshot, metadata, detail, succeeded);
    }

    function requestSyncJournal(phase, action, repository, epoch, operationId,
            snapshot, metadata, detail, succeeded) {
        if (!authority.instance || !Custody.owns(authority.custody, authority.lease)) {
            if (!authority.error)
                authority.error = "JOURNAL WRITER IS NOT READY";
            return null;
        }
        const repo = String(repository || "").trim();
        const current = authority.activeSync;
        const original = String(operationId || "");
        if (authority.undo || authority.queued || !repo || !Number.isSafeInteger(epoch) || epoch < 0
                || !journalKindForAction(action)
                || !snapshot || snapshot.repository !== repo
                || (phase !== "BEFORE" && phase !== "AFTER" && phase !== "CANCEL")
                || (phase === "BEFORE" ? (!!current || !!original)
                    : (!current || current.operationId !== original
                        || current.repository !== repo || current.epoch !== epoch || current.action !== action))) {
            authority.error = "INVALID OR BUSY SYNC JOURNAL REQUEST";
            return null;
        }
        if (authority.nextReceiptId >= Number.MAX_SAFE_INTEGER) {
            authority.error = "SYNC JOURNAL TICKET EXHAUSTED";
            return null;
        }

        const ticket = Object.freeze({requestId: ++authority.nextReceiptId,
            phase: phase, action: action, repository: repo, epoch: epoch, operationId: original});
        authority.queued = {ticket: ticket, snapshot: snapshot, metadata: metadata,
            detail: detail, succeeded: succeeded === true};
        Qt.callLater(client.dispatchSyncJournal);
        return ticket;
    }

    function dispatchSyncJournal() {
        const request = authority.queued;
        if (!request || request.dispatched)
            return;
        request.dispatched = true;
        const ticket = request.ticket;
        if (holdsExternal()) {
            if (ticket.phase === "BEFORE" && (repositoryPath.trim() !== ticket.repository
                    || selectionEpoch !== ticket.epoch)) {
                emitSyncReceipt(ticket, ticket.operationId, false, "SYNC JOURNAL REPOSITORY OR SELECTION CHANGED");
                return;
            }
            try {
                receiptTimeout.restart();
                if (authority.instance.requestJournal(ticket, request) !== true)
                    holdExternalWriter("JOURNAL WRITER COULD NOT ACCEPT TICKET");
            } catch (_) {
                holdExternalWriter("JOURNAL WRITER TRANSPORT FAILED");
            }
            return;
        }
        let operationId = ticket.operationId;
        let acknowledged = false;
        if (ticket.phase === "BEFORE") {
            // Refuse before touching disk if UI intent changed in the queue.
            if (repositoryPath.trim() !== ticket.repository || selectionEpoch !== ticket.epoch)
                authority.error = "SYNC JOURNAL REPOSITORY OR SELECTION CHANGED";
            else {
                const kind = journalKindForAction(ticket.action);
                operationId = beginForOwner(kind, request.snapshot, request.metadata, request);
                acknowledged = !!operationId;
                if (acknowledged)
                    authority.activeSync = {operationId: operationId,
                        repository: ticket.repository, epoch: ticket.epoch, action: ticket.action};
            }
        } else {
            // Terminalize the original ID even when the UI now reviews B.
            acknowledged = finishOperation(operationId, request.snapshot, request.detail,
                ticket.phase === "AFTER" && request.succeeded);
            if (acknowledged)
                authority.activeSync = null;
        }
        emitSyncReceipt(ticket, operationId, acknowledged, client.storageError);
    }

    function holdExternalWriter(reason) {
        if (!holdsExternal())
            return;
        Custody.markUncertain(authority.custody, authority.lease);
        if (!authority.holdReason)
            authority.holdReason = reason + " // NO FALLBACK";
        receiptTimeout.stop();
        const pending = authority.queued;
        if (pending && !pending.receiptReady)
            emitSyncReceipt(pending.ticket, pending.ticket.operationId, false, authority.holdReason);
    }

    function finishExternalJournalRequest(reply) {
        const pending = authority.queued;
        if (!holdsExternal() || !Custody.owns(authority.custody, authority.lease)
                || !pending || !pending.dispatched || pending.receiptReady || !reply)
            return;
        const ticket = pending.ticket;
        if (reply.requestId !== ticket.requestId || reply.phase !== ticket.phase || reply.action !== ticket.action
                || reply.repository !== ticket.repository || reply.epoch !== ticket.epoch
                || (ticket.phase !== "BEFORE" && reply.operationId !== ticket.operationId)
                || (reply.acknowledged !== true && reply.acknowledged !== false)
                || (ticket.phase === "BEFORE" && reply.acknowledged === true
                    && (typeof reply.operationId !== "string" || !reply.operationId)))
            return; // Unmatched/late receipts do not extend the deadline.

        receiptTimeout.stop();
        const operationId = reply.operationId || ticket.operationId;
        authority.metrics = {profile: reply.profile || {},
            encodeMs: Number(reply.encodeMs || 0), writeMs: Number(reply.writeMs || 0)};
        if (reply.acknowledged) {
            authority.error = "";
            authority.activeSync = ticket.phase === "BEFORE" ? {operationId: operationId,
                repository: ticket.repository, epoch: ticket.epoch, action: ticket.action} : null;
        } else {
            holdExternalWriter(String(reply.error || "JOURNAL WRITER DID NOT ACKNOWLEDGE SAVE"));
            return;
        }
        emitSyncReceipt(ticket, operationId, true, "");
    }

    function emitSyncReceipt(ticket, operationId, acknowledged, error) {
        const receipt = Object.freeze({requestId: ticket.requestId,
            phase: ticket.phase, action: ticket.action, repository: ticket.repository, epoch: ticket.epoch,
            operationId: operationId, acknowledged: acknowledged,
            error: acknowledged ? "" : error});
        // Release any captured state before notifying the initiating service.
        authority.queued = {ticket: ticket, dispatched: true, receiptReady: true};
        Qt.callLater(function() {
            if (!authority.queued || authority.queued.ticket !== ticket)
                return;
            authority.queued = null;
            // A valid saved BEFORE isn't an authorization to start Git if
            // its external writer was lost before handing the receipt back.
            if (receipt.phase === "BEFORE" && receipt.acknowledged && holdsExternal()
                    && !Custody.owns(authority.custody, authority.lease)) {
                client.journalReceipt(Object.assign({}, receipt, {
                    acknowledged: false, error: client.storageError
                }));
                return;
            }
            if (ticket.action === "undo-selected")
                authority.deliveredUndoReceipts.set(receipt, ticket);
            client.journalReceipt(receipt);
        });
    }

    function beginOperation(kind, beforeState, metadata) {
        return beginForOwner(kind, beforeState, metadata, null);
    }

    function beginForOwner(kind, beforeState, metadata, queuedRequest, undoAdmission) {
        if (!isInline()) {
            authority.error = "SYNCHRONOUS JOURNAL MUTATIONS HELD // NO INLINE FALLBACK";
            return "";
        }
        if (authority.undo && (authority.undo.admission !== undoAdmission || authority.undo.phase !== "STARTING")) {
            authority.error = "UNDO HAS EXCLUSIVE JOURNAL CUSTODY";
            return "";
        }
        if (authority.queued && authority.queued !== queuedRequest) {
            authority.error = "SYNC JOURNAL RECEIPT STILL PENDING";
            return "";
        }
        const repository = String(repositoryPath || "").trim();
        const attempt = Custody.reserveBegin(authority.custody, authority.lease, repository);
        authority.error = attempt.error || "";
        if (!attempt.reservation)
            return "";

        let operationId = "";
        try {
            operationId = authority.instance.beginOperation(kind, beforeState, metadata);
        } catch (_) {
            markWriteUncertain();
            return "";
        }

        Custody.finishBegin(authority.custody, authority.lease, attempt.reservation, operationId);
        if (!operationId && authority.instance.storageError)
            markWriteUncertain();
        return operationId;
    }

    function finishOperation(operationId, afterState, detail, success, undoAdmission) {
        if (!isInline()) {
            authority.error = "SYNCHRONOUS JOURNAL MUTATIONS HELD // NO INLINE FALLBACK";
            return false;
        }
        if (authority.undo && (authority.undo.admission !== undoAdmission || authority.undo.phase !== "CLOSING"))
            return false;
        if (!Custody.owns(authority.custody, authority.lease)
                || authority.custody.reservation)
            return false;
        authority.error = "";
        let acknowledged;
        try {
            acknowledged = success
                ? authority.instance.completeOperation(operationId, afterState, detail)
                : authority.instance.failOperation(operationId, afterState, detail);
        } catch (_) {
            markWriteUncertain();
            return false;
        }
        Custody.finishTerminal(authority.custody, authority.lease, operationId, acknowledged);
        if (!acknowledged && authority.instance.storageError)
            markWriteUncertain();
        return acknowledged;
    }

    function completeOperation(operationId, afterState, detail) {
        return finishOperation(operationId, afterState, detail, true);
    }

    function failOperation(operationId, afterState, detail) {
        return finishOperation(operationId, afterState, detail, false);
    }

    function markSelectedUndoResult(admission, undoOperationId, success, detail) {
        if (!isInline()) {
            authority.error = "SYNCHRONOUS JOURNAL MUTATIONS HELD // NO INLINE FALLBACK";
            return false;
        }
        const running = authority.undo;
        if (!running || running.admission !== admission || running.phase !== "TERMINAL_SAVED"
                || !undoOperationId || running.undoId !== undoOperationId)
            return false;
        if (!Custody.owns(authority.custody, authority.lease)
                || authority.custody.reservation)
            return false;
        authority.error = "";
        try {
            const acknowledged = authority.instance.markUndoResult(
                admission.originalId, undoOperationId, success, detail
            );
            if (!acknowledged && authority.instance.storageError)
                markWriteUncertain();
            return acknowledged;
        } catch (_) {
            markWriteUncertain();
            return false;
        }
    }
}
