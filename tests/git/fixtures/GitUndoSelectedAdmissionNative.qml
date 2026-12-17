import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_UNDO_SELECTED_REPO")
    readonly property string condition: Quickshell.env("GIT_UNDO_SELECTED_CONDITION")
    readonly property bool refusesWithoutBegin: ["duplicate-repo", "duplicate-local", "forged", "stale", "queued-stale", "evicted", "already"].includes(condition)
    property bool requested: false
    property bool beforeSaved: false
    property bool terminalSaved: false
    property int tick: 0
    property string journalPath: ""

    GitService {
        id: gitService
        discoverOnStartup: false
        repoPath: harness.repo
        repoRoot: harness.repo
        repoIsLocal: true
        branch: "main"
    }
    GitRepositorySnapshotService { id: repositorySnapshotService; repositoryPath: gitService.repoRoot }
    // EXACT_PRODUCTION_JOURNAL
    // EXACT_PRODUCTION_RECOVERY
    FileView { id: evidence; path: ""; blockLoading: true; printErrors: false }
    FileView {
        id: go
        path: Quickshell.env("GIT_UNDO_SELECTED_GO")
        blockLoading: true
        printErrors: false
    }

    function require(ok, reason) {
        if (!ok) {
            console.error("GIT_UNDO_SELECTED_FAIL " + reason);
            Qt.exit(1);
        }
        return ok;
    }

    Component.onCompleted: {
        journalPath = Quickshell.dataDir + "/git-operation-journal.json";
        console.warn("GIT_UNDO_SELECTED_DATA " + Quickshell.dataDir);
    }

    Connections {
        target: operationJournalService
        function onOperationStarted(id, record) {
            if (!harness.require(operationRecoveryService.busy && operationRecoveryService.exitCode < 0,
                    "native owner records Undo before any Git process completion")) return;
            evidence.path = harness.journalPath;
            const disk = JSON.parse(evidence.text() || "{}");
            if (!harness.require(Array.isArray(disk.entries) && disk.entries.some(r => r.id === id
                    && r.kind === "UNDO/BRANCH_WORKSPACE/CREATE" && r.status === "RUNNING"
                    && r.metadata.originalOperationId === "undo-target" && r.repository === harness.repo),
                    "read exact full disk checkpoint and original identity before Git")) return;
            const owner = operationJournalService;
            const snapshot = {repository: harness.repo};
            if (!harness.require(owner.beginOperation("OTHER", snapshot, {}) === ""
                    && owner.requestSyncJournal("BEFORE", "fetch", harness.repo, gitService.repoSelectionEpoch,
                        "", snapshot, {}, "", false) === null,
                    "no second producer can enter while protected Undo owns the journal")) return;
            harness.beforeSaved = true;
            if (harness.condition === "saved-stale") {
                gitService.repoPath = harness.repo + "-different";
                gitService.repoPath = harness.repo;
            }
        }

        function onOperationFinished(id, success, record) {
            if (!harness.require(operationRecoveryService.busy && record.kind === "UNDO/BRANCH_WORKSPACE/CREATE",
                    "physical terminal save precedes the UI releasing Undo")) return;
            harness.terminalSaved = true;
        }
    }

    Connections {
        target: operationRecoveryService
        function onPendingUndoTicketChanged() {
            const ticket = operationRecoveryService.pendingUndoTicket;
            if (!ticket) return;
            if (harness.condition === "queued-stale" && ticket.phase === "BEFORE") {
                gitService.repoPath = harness.repo + "-different";
                gitService.repoPath = harness.repo;
            }
            if (harness.condition !== "fake-receipt") return;
            const owner = operationJournalService;
            owner.journalReceipt(Object.assign({}, ticket, {acknowledged: true,
                operationId: ticket.phase === "BEFORE" ? "forged-undo" : ticket.operationId}));
            harness.require(operationRecoveryService.busy && operationRecoveryService.pendingUndoTicket === ticket,
                "an identically keyed fabricated receipt cannot be consumed");
        }
        function onRecoveryFinished(originalId, succeeded, detail) {
            const target = {
                "success": "DELETED CREATED BRANCH", "fake-receipt": "DELETED CREATED BRANCH",
                "queued-stale": "UNDO JOURNAL RECORD COULD NOT START", "duplicate-repo": "AMBIGUOUS",
                "duplicate-local": "AMBIGUOUS", "forged": "SELECTION STALE", "stale": "SELECTION STALE",
                "evicted": "EVICTED", "already": "SELECTION STALE",
                "saved-stale": "UNDO CANCELLED", "moved": "BRANCH MOVED",
                "checked-out": "CURRENTLY CHECKED OUT",
                "before-fail": "UNDO JOURNAL RECORD COULD NOT START",
                "after-fail": "UNDO JOURNAL OUTCOME UNCONFIRMED // Git succeeded"
            }[harness.condition];
            if (!harness.require(originalId === "undo-target" && target && detail.includes(target)
                    && succeeded === (["success", "fake-receipt"].includes(harness.condition))
                    && harness.beforeSaved === !(harness.refusesWithoutBegin || harness.condition === "before-fail")
                    && harness.terminalSaved === !(harness.refusesWithoutBegin || ["before-fail", "after-fail"].includes(harness.condition)),
                    "expected " + harness.condition + ": " + detail)) return;
            console.warn("GIT_UNDO_SELECTED_PASS " + harness.condition);
            Qt.exit(0);
        }
    }

    Timer {
        interval: 40
        repeat: true
        running: true
        onTriggered: {
            if (++harness.tick > 320) {
                harness.require(false, "timeout");
                return;
            }
            if (harness.requested) return;
            if (!go.text()) {
                go.reload();
                return;
            }
            harness.requested = true;
            const owner = operationJournalService;
            if (!harness.require(owner.ensureLoaded(), "selected history successfully loaded from disposable disk")) return;
            const row = owner.reviewRows().find(r => r.kind === "BRANCH_WORKSPACE/CREATE" && r.id === "undo-target");
            const details = row && owner.reviewUndoSelectionAt(row.sourceIndex, row.id);
            if (!harness.require(details && details.record && details.selection && !details.selection.before,
                    "view receives read-only detail separately from its opaque execution selector")) return;
            if (harness.condition !== "already" && !harness.require(operationRecoveryService.preview(details.record).allowed,
                    "existing real exact guarded strategy remains previewable")) return;
            if (harness.condition === "stale") {
                gitService.repoPath = harness.repo + "-different";
                gitService.repoPath = harness.repo;
            }
            operationRecoveryService.executeSelected(harness.condition === "forged"
                ? Object.assign({}, details.selection) : details.selection);
        }
    }
}
