import QtQuick
import Quickshell
import "services/git"
import "services/git/GitJournalOwnerLease.js" as Custody

ShellRoot {
    id: harness
    property int started: 0
    property int completed: 0
    property string finalId: ""

    QtObject {
        id: gitService
        property bool repoIsLocal: true
        property int repoSelectionEpoch: 0
        property string operationRepoRoot: "/fixture/repo-a"
        property string cloneDestinationPath: ""
    }

    // EXACT_PRODUCTION_CLIENT
    Connections {
        target: operationJournalService
        function onOperationStarted(operationId, record) {
            if (record.id === operationId && record.status === "RUNNING")
                ++harness.started;
        }
        function onOperationFinished(operationId, success, record) {
            if (record.id === operationId && record.status === (success ? "COMPLETE" : "FAILED")) {
                ++harness.completed;
                harness.finalId = operationId;
            }
        }
    }

    function require(ok, label) {
        if (!ok) {
            console.error("GIT_JOURNAL_CLIENT_FAIL // " + label);
            Qt.exit(1);
        }
        return ok;
    }

    function snapshot(repository, head) {
        return {repository:repository, head:head, refs:[{ref:"fixture-ref"}],
            recoveryClass:"REF_RECOVERABLE"};
    }

    function witnessLease() {
        const state = Custody.create();
        const inline = Custody.claim(state, "INLINE");
        const other = Custody.claim(Custody.create(), "WORKER");
        if (!require(inline && other && Custody.claim(state, "WORKER") === null
                && Custody.claim(state, "INLINE") === null
                && !!Custody.reserveBegin(state, other, "repo-a").error,
                "reject a duplicate or unrelated owner lease"))
            return false;

        const reserve = Custody.reserveBegin(state, inline, "repo-a").reservation;
        if (!require(!!reserve && !!Custody.reserveBegin(state, inline, "repo-a").error
                && !Custody.finishBegin(state, other, reserve, "stale")
                && Custody.finishBegin(state, inline, reserve, "record-a")
                && !!Custody.reserveBegin(state, inline, "repo-b").error
                && !Custody.finishTerminal(state, inline, "record-a", false)
                && !!Custody.reserveBegin(state, inline, "repo-b").error,
                "synchronous/async receipt boundaries cannot release a failed reservation"))
            return false;

        const workerState = Custody.create();
        const worker = Custody.claim(workerState, "WORKER");
        const workerBegin = Custody.reserveBegin(workerState, worker, "repo-a").reservation;
        return require(!!workerBegin && Custody.markUncertain(workerState, worker)
                && !Custody.finishBegin(workerState, worker, workerBegin, "late receipt")
                && !!Custody.reserveBegin(workerState, worker, "repo-a").error
                && Custody.claim(workerState, "INLINE") === null,
                "simulated worker connection loss does not allow a late receipt or inline fallback");
    }

    Timer {
        interval: 50
        running: true
        onTriggered: {
            if (!harness.witnessLease()) return;
            const client = operationJournalService;
            const repoA = gitService.operationRepoRoot;
            const repoB = "/fixture/repo-b";
            if (!harness.require(!client.loadRequested && client.reviewRows().length === 0,
                    "cold facade does not read disk on construction or summary observation")) return;
            const original = client.beginOperation("CONTROL/PULL", harness.snapshot(repoA, "before-a"), {});
            if (!harness.require(!!original && harness.started === 1 && client.loadRequested
                    && client.recordById(original).status === "RUNNING",
                    "real inline durable BEGIN acknowledgement and forwarded operation signal")) return;

            gitService.operationRepoRoot = repoB;
            if (!harness.require(client.beginOperation("CONTROL/PULL", harness.snapshot(repoB, "wrong"), {}) === ""
                    && client.storageError.includes("ANOTHER REPOSITORY")
                    && !client.reviewRows().length && harness.started === 1,
                    "repo review can move, new mutation cannot cross the in-flight owner"))
                return;

            if (!harness.require(client.completeOperation(original, harness.snapshot(repoA, "after-a"), "fixture")
                    && harness.completed === 1 && harness.finalId === original
                    && client.recordById(original).repository === repoA,
                    "original durable terminal acknowledgement retains its repository"))
                return;

            const secondary = client.beginOperation("CONTROL/PULL", harness.snapshot(repoB, "before-b"), {});
            if (!harness.require(!!secondary && secondary !== original
                    && client.failOperation(secondary, harness.snapshot(repoB, "after-b"), "fixture refusal")
                    && harness.started === 2 && harness.completed === 2,
                    "new repository admitted once original terminal save acknowledged"))
                return;

            gitService.operationRepoRoot = repoA;
            const rows = client.reviewRows();
            if (!harness.require(rows.length === 1 && rows[0].id === original && rows[0].before === undefined
                    && client.reviewRecordAt(rows[0].sourceIndex, original).before.refs[0].ref === "fixture-ref",
                    "same owner supplies summaries and exact evidence")) return;

            const review = client.reviewUndoSelectionAt(rows[0].sourceIndex, original);
            const grant = client.acquireUndoAdmission(review.selection);
            if (!harness.require(!!grant && client.undoAdmissionCurrent(grant.admission)
                    && client.beginOperation("OTHER", harness.snapshot(repoA, "wrong"), {}) === "",
                    "exact selected Undo excludes other mutations")) return;
            let undoTicket = null;
            let undo = "";
            function consume(receipt) {
                if (!undoTicket || receipt.requestId !== undoTicket.requestId) return;
                if (undoTicket.phase === "BEFORE") {
                    undo = receipt.operationId;
                    if (!harness.require(receipt.acknowledged && !!undo
                            && !client.authorizeSelectedUndoDispatch(grant.admission, undo)
                            && client.consumeSelectedUndoReceipt(undoTicket, receipt)
                            && !client.consumeSelectedUndoReceipt(undoTicket, receipt)
                            && !client.markSelectedUndoResult(grant.admission, undo, true, "too early")
                            && client.authorizeSelectedUndoDispatch(grant.admission, undo)
                            && !client.authorizeSelectedUndoDispatch(grant.admission, undo)
                            && !client.markSelectedUndoResult(grant.admission, undo, true, "too early"),
                            "only an observed, exact BEFORE grants one real dispatch")) return;
                    undoTicket = client.requestSelectedUndoJournal("AFTER", grant.admission, undo,
                        harness.snapshot(repoA, "post-undo"), null, "fixture only", true);
                    harness.require(!!undoTicket, "same owner accepts the exact terminal ticket");
                    return;
                }
                if (!harness.require(receipt.acknowledged && receipt.operationId === undo
                        && client.consumeSelectedUndoReceipt(undoTicket, receipt)
                        && client.recordById(original).undoOperationId === undo
                        && client.recordById(original).undoState === "UNDONE",
                        "the same owner finalizes both Undo saves before the terminal receipt")) return;
                client.journalReceipt.disconnect(consume);
                console.warn("GIT_JOURNAL_CLIENT_DATA " + Quickshell.dataDir);
                console.warn("GIT_JOURNAL_CLIENT_NATIVE_PASS");
                Qt.exit(0);
            }
            client.journalReceipt.connect(consume);
            undoTicket = client.requestSelectedUndoJournal("BEFORE", grant.admission, "",
                harness.snapshot(repoA, "pre-undo"),
                {originalOperationId: original, originalKind: "CONTROL/PULL"}, "", false);
            harness.require(!!undoTicket, "same owner queues Undo BEFORE");
        }
    }
}
