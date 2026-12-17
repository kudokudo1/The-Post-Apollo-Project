import QtQuick
import Quickshell
import "GitJournalOwnerLease.js" as Custody

// All GitW consumers use this one client. Production selects the installed
// inline owner once. There is no service injection, worker launch, change of
// backend, or environment switch here. A later worker transport must meet
// the same receipt contract without ever arming this inline owner alongside it.
Scope {
    id: client

    property string repositoryPath: ""
    property int selectionEpoch: 0
    readonly property bool loadRequested: inlineOwner.loadRequested
    readonly property string storageError: authority.error || inlineOwner.storageError
    readonly property var lastMutationProfile: inlineOwner.lastMutationProfile
    readonly property int lastPersistSerializationMs: inlineOwner.lastPersistSerializationMs
    readonly property int lastPersistWriteMs: inlineOwner.lastPersistWriteMs

    signal journalReceipt(var receipt)
    signal operationStarted(string operationId, var record)
    signal operationFinished(string operationId, bool success, var record)

    QtObject {
        id: authority
        readonly property var custody: Custody.create()
        readonly property var inlineLease: Custody.claim(custody, "INLINE")
        property string error: ""
        property double nextReceiptId: 0
        property var queued: null
        property var activePull: null
    }

    GitOperationJournalService {
        id: inlineOwner
        deferInitialLoad: true
        repositoryPath: client.repositoryPath
        onOperationStarted: (operationId, record) => client.operationStarted(operationId, record)
        onOperationFinished: (operationId, success, record) => client.operationFinished(operationId, success, record)
    }

    function ensureLoaded() {
        // Opening existing data may run the existing migration/repair write.
        // It must be owned just like an explicit mutation.
        if (!Custody.owns(authority.custody, authority.inlineLease))
            return false;
        try {
            const ready = inlineOwner.ensureLoaded();
            if (!ready && inlineOwner.storageError)
                markWriteUncertain();
            return ready;
        } catch (_) {
            markWriteUncertain();
            return false;
        }
    }

    function reviewRows() {
        return inlineOwner.reviewRows();
    }

    function reviewRecordAt(sourceIndex, expectedId) {
        return inlineOwner.reviewRecordAt(sourceIndex, expectedId);
    }

    function recordById(operationId) {
        return String(operationId || "") && ensureLoaded()
            ? inlineOwner.recordById(operationId) : null;
    }

    function markWriteUncertain() {
        Custody.markUncertain(authority.custody, authority.inlineLease);
        if (!inlineOwner.storageError)
            authority.error = "JOURNAL OWNER WRITE OUTCOME UNKNOWN";
    }

    // Only Pull uses the deferred receipt seam today. It is the same owner
    // and the same native save, not another process or a fallback writer.
    // The ticket is already fixed before either its work or its reply runs.
    function requestPullJournal(phase, repository, epoch, operationId,
            snapshot, metadata, detail, succeeded) {
        const repo = String(repository || "").trim();
        const current = authority.activePull;
        const original = String(operationId || "");
        if (authority.queued || !repo || !Number.isSafeInteger(epoch) || epoch < 0
                || !snapshot || snapshot.repository !== repo
                || (phase !== "BEFORE" && phase !== "AFTER" && phase !== "CANCEL")
                || (phase === "BEFORE" ? (!!current || !!original)
                    : (!current || current.operationId !== original
                        || current.repository !== repo || current.epoch !== epoch))) {
            authority.error = "INVALID OR BUSY PULL JOURNAL REQUEST";
            return null;
        }
        if (authority.nextReceiptId >= Number.MAX_SAFE_INTEGER) {
            authority.error = "PULL JOURNAL TICKET EXHAUSTED";
            return null;
        }

        const ticket = Object.freeze({requestId: ++authority.nextReceiptId,
            phase: phase, repository: repo, epoch: epoch, operationId: original});
        authority.queued = {ticket: ticket, snapshot: snapshot, metadata: metadata,
            detail: detail, succeeded: succeeded === true};
        Qt.callLater(client.dispatchPullJournal);
        return ticket;
    }

    function dispatchPullJournal() {
        const request = authority.queued;
        if (!request || request.dispatched)
            return;
        request.dispatched = true;
        const ticket = request.ticket;
        let operationId = ticket.operationId;
        let acknowledged = false;
        if (ticket.phase === "BEFORE") {
            // Refuse before touching disk if UI intent changed in the queue.
            if (repositoryPath.trim() !== ticket.repository || selectionEpoch !== ticket.epoch)
                authority.error = "PULL JOURNAL REPOSITORY OR SELECTION CHANGED";
            else {
                operationId = beginForOwner("CONTROL/PULL", request.snapshot, request.metadata, request);
                acknowledged = !!operationId;
                if (acknowledged)
                    authority.activePull = {operationId: operationId,
                        repository: ticket.repository, epoch: ticket.epoch};
            }
        } else {
            // Terminalize the original ID even when the UI now reviews B.
            acknowledged = finishOperation(operationId, request.snapshot, request.detail,
                ticket.phase === "AFTER" && request.succeeded);
            if (acknowledged)
                authority.activePull = null;
        }
        const receipt = Object.freeze({requestId: ticket.requestId,
            phase: ticket.phase, repository: ticket.repository, epoch: ticket.epoch,
            operationId: operationId, acknowledged: acknowledged,
            error: acknowledged ? "" : client.storageError});
        // Do not retain captured snapshots past the synchronous writer call.
        authority.queued = {ticket: ticket, dispatched: true};
        Qt.callLater(function() {
            if (!authority.queued || authority.queued.ticket !== ticket)
                return;
            authority.queued = null;
            client.journalReceipt(receipt);
        });
    }

    function beginOperation(kind, beforeState, metadata) {
        return beginForOwner(kind, beforeState, metadata, null);
    }

    function beginForOwner(kind, beforeState, metadata, queuedRequest) {
        if (authority.queued && authority.queued !== queuedRequest) {
            authority.error = "PULL JOURNAL RECEIPT STILL PENDING";
            return "";
        }
        const repository = String(repositoryPath || "").trim();
        const attempt = Custody.reserveBegin(authority.custody, authority.inlineLease, repository);
        authority.error = attempt.error || "";
        if (!attempt.reservation)
            return "";

        let operationId = "";
        try {
            operationId = inlineOwner.beginOperation(kind, beforeState, metadata);
        } catch (_) {
            markWriteUncertain();
            return "";
        }

        Custody.finishBegin(authority.custody, authority.inlineLease, attempt.reservation, operationId);
        if (!operationId && inlineOwner.storageError)
            markWriteUncertain();
        return operationId;
    }

    function finishOperation(operationId, afterState, detail, success) {
        if (!Custody.owns(authority.custody, authority.inlineLease)
                || authority.custody.reservation)
            return false;
        authority.error = "";
        let acknowledged;
        try {
            acknowledged = success
                ? inlineOwner.completeOperation(operationId, afterState, detail)
                : inlineOwner.failOperation(operationId, afterState, detail);
        } catch (_) {
            markWriteUncertain();
            return false;
        }
        Custody.finishTerminal(authority.custody, authority.inlineLease, operationId, acknowledged);
        if (!acknowledged && inlineOwner.storageError)
            markWriteUncertain();
        return acknowledged;
    }

    function completeOperation(operationId, afterState, detail) {
        return finishOperation(operationId, afterState, detail, true);
    }

    function failOperation(operationId, afterState, detail) {
        return finishOperation(operationId, afterState, detail, false);
    }

    function markUndoResult(operationId, undoOperationId, success, detail) {
        if (!Custody.owns(authority.custody, authority.inlineLease)
                || authority.custody.reservation)
            return false;
        authority.error = "";
        try {
            const acknowledged = inlineOwner.markUndoResult(
                operationId, undoOperationId, success, detail
            );
            if (!acknowledged && inlineOwner.storageError)
                markWriteUncertain();
            return acknowledged;
        } catch (_) {
            markWriteUncertain();
            return false;
        }
    }
}
