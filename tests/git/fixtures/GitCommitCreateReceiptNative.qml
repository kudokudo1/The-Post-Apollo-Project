import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_COMMIT_CREATE_FIXTURE_REPO")
    readonly property string condition: Quickshell.env("GIT_COMMIT_CREATE_FIXTURE_CONDITION")
    readonly property string message: "Approved creation\n\nExact second paragraph."
    readonly property bool cancels: condition === "epoch" || condition === "message"
    readonly property bool negative: ["epoch", "message", "index", "head", "before-fail", "after-fail", "no-staged"].includes(condition)
    property bool requested: false
    property bool before: false
    property bool terminal: false
    property bool done: false
    property int ticks: 0
    property string evidencePath: ""
    property bool mutationFinished: false
    property var heldBefore: null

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
    // EXACT_PRODUCTION_CHANGES

    // Used only in the two external-mutation cases to hold delivery while a
    // real second local Git process writes the deliberately changed fixture
    // state. It never owns any data, storage, or operation ID independently.
    QtObject {
        id: delayedReceipt
        readonly property string storageError: operationJournalService.storageError
        signal journalReceipt(var receipt)
        function requestCommitCreateJournal(phase, repo, epoch, id, snap, meta, detail, success) {
            return operationJournalService.requestCommitCreateJournal(phase, repo, epoch, id, snap, meta, detail, success);
        }
    }

    FileView { id: evidence; path: ""; blockLoading: true; printErrors: false }
    FileView {
        id: startGate
        path: Quickshell.env("GIT_COMMIT_CREATE_FIXTURE_GO")
        blockLoading: true
        printErrors: false
    }
    Process {
        id: externalGit
        onExited: function(code, status) {
            if (!harness.require(code === 0, "external Git mutates only the fixture's intended state")) return;
            harness.mutationFinished = true;
            if (harness.heldBefore)
                delayedReceipt.journalReceipt(harness.heldBefore);
        }
    }

    function require(ok, detail) {
        if (!ok) {
            console.error("GIT_COMMIT_CREATE_RECEIPT_FAIL " + detail + " // " + changesService.lastError);
            Qt.exit(1);
        }
        return ok;
    }

    Component.onCompleted: {
        evidencePath = Quickshell.dataDir + "/git-operation-journal.json";
        console.warn("GIT_COMMIT_CREATE_DATA " + Quickshell.dataDir);
    }

    Connections {
        target: operationJournalService
        function onOperationStarted(id, record) {
            const pending = changesService.commitCreatePending;
            if (!harness.require(pending && changesService.actionBusy && changesService.actionExitCode < 0
                    && pending.ticket.phase === "BEFORE", "no Commit process launched at native BEFORE save")) return;
            evidence.path = harness.evidencePath;
            const disk = JSON.parse(evidence.text() || "{}");
            if (!harness.require(Array.isArray(disk.entries) && disk.entries.some(r => r.id === id
                    && r.kind === "CHANGES/COMMIT" && r.status === "RUNNING"
                    && r.before.repository === harness.repo && r.before.commitCreateWitness === undefined
                    && r.metadata.arguments[0] === harness.message && r.metadata.arguments[1] === "0"),
                    "read actual checkpoint BEFORE; historical message retained but no new witness field")) return;
            const forged = Object.assign({}, pending.ticket, {operationId: id, acknowledged: true});
            changesService.receiveCommitCreateReceipt(Object.assign({}, forged, {action: "fetch"}));
            changesService.receiveCommitCreateReceipt(Object.assign({}, forged, {epoch: pending.ticket.epoch + 1}));
            if (!harness.require(changesService.commitCreatePending === pending && changesService.actionExitCode < 0,
                    "wrong type and stale epoch do not dispatch Commit")) return;
            harness.before = true;
            if (harness.condition === "epoch") {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoPath = harness.repo;
            } else if (harness.condition === "message") {
                changesService.pendingArguments = ["not approved", "0", "", "0"];
            } else if (harness.condition === "index") {
                externalGit.exec(["git", "-C", harness.repo, "add", "--", "other.txt"]);
            } else if (harness.condition === "head") {
                externalGit.exec(["git", "-C", harness.repo, "symbolic-ref", "HEAD", "refs/heads/other-head"]);
            }
        }

        function onJournalReceipt(receipt) {
            if (harness.condition !== "index" && harness.condition !== "head") return;
            if (receipt.phase === "BEFORE" && !harness.mutationFinished)
                harness.heldBefore = receipt;
            else
                delayedReceipt.journalReceipt(receipt);
        }

        function onOperationFinished(id, success, record) {
            const pending = changesService.commitCreatePending;
            if (!harness.require(changesService.actionBusy && !harness.done && pending
                    && pending.ticket.phase === (harness.cancels ? "CANCEL" : "AFTER"),
                    "both native writes acknowledged before publishing completion")) return;
            harness.terminal = harness.require(success === !harness.negative
                && record.status === (success ? "COMPLETE" : "FAILED")
                && record.repository === harness.repo && record.after.commitCreateWitness === undefined,
                "same physical writer closes original operation and preserves metadata");
        }
    }

    Connections {
        target: changesService
        function onActionFinished(action, success, detail) {
            const expected = {
                "success": "COMMITTED", "empty": "COMMITTED", "unborn": "COMMITTED", "split": "COMMITTED",
                "epoch": "COMMIT CANCELLED", "message": "COMMIT CANCELLED",
                "index": "HEAD OR INDEX CHANGED", "head": "HEAD OR INDEX CHANGED",
                "before-fail": "JOURNAL RECORD COULD NOT START",
                "no-staged": "NO STAGED CHANGES",
                "after-fail": "Git subprocess succeeded; AFTER journal save unconfirmed"
            }[harness.condition];
            if (!harness.require(action === "COMMIT" && expected && detail.includes(expected)
                    && success === !harness.negative && harness.before === (harness.condition !== "before-fail")
                    && harness.terminal === !["before-fail", "after-fail"].includes(harness.condition),
                    "exact result for " + harness.condition + ": " + detail)) return;
            harness.done = true;
            console.warn("GIT_COMMIT_CREATE_RECEIPT_PASS " + harness.condition);
            Qt.exit(0);
        }
    }

    Timer {
        interval: 40
        repeat: true
        running: true
        onTriggered: {
            if (++harness.ticks > 320) {
                harness.require(false, "timed out");
                return;
            }
            if (harness.requested) return;
            if (!startGate.text()) {
                startGate.reload();
                return;
            }
            harness.requested = true;
            harness.require(changesService.commit(harness.message, false, false, harness.condition === "empty", false),
                "the actual Changes page Commit entrypoint starts only for explicit requests");
        }
    }
}
