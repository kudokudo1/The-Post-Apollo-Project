import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_COMMIT_CREATE_FIXTURE_REPO")
    readonly property string condition: Quickshell.env("GIT_COMMIT_CREATE_FIXTURE_CONDITION")
    readonly property bool amend: condition.startsWith("amend-")
    readonly property bool bootstrap: ["amend-unborn", "amend-missing-approval"].includes(condition)
    readonly property bool noBefore: ["before-fail", "amend-before-fail", "amend-old-preview"].includes(condition)
    readonly property string actionType: amend ? "commit-amend" : "commit-create"
    readonly property string message: condition === "amend-preserve" ? "" : "Approved creation\n\nExact second paragraph."
    readonly property bool cancels: ["epoch", "message", "amend-epoch", "amend-message"].includes(condition)
    readonly property bool negative: ["epoch", "message", "index", "head", "before-fail", "after-fail", "no-staged",
        "amend-epoch", "amend-message", "amend-index", "amend-head", "amend-oid", "amend-sign-toggle", "amend-old-preview",
        "amend-before-fail", "amend-after-fail", "amend-sign-refusal", "amend-hook-refusal"].includes(condition)
    readonly property bool interleaves: ["index", "head", "amend-index", "amend-head", "amend-oid", "amend-sign-toggle"].includes(condition)
    property bool inspectionRequested: false
    property bool previewChanged: false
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
        function requestCommitAmendJournal(phase, repo, epoch, id, snap, meta, detail, success) {
            return operationJournalService.requestCommitAmendJournal(phase, repo, epoch, id, snap, meta, detail, success);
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
            if (harness.condition === "amend-old-preview") {
                harness.previewChanged = true;
                return;
            }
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
            const pending = changesService.deferredMutationPending;
            if (!harness.require(pending && changesService.actionBusy && changesService.actionExitCode < 0
                    && pending.ticket.phase === "BEFORE", "no Commit process launched at native BEFORE save")) return;
            evidence.path = harness.evidencePath;
            const disk = JSON.parse(evidence.text() || "{}");
            if (!harness.require(Array.isArray(disk.entries) && disk.entries.some(r => r.id === id
                    && r.kind === "CHANGES/COMMIT" && r.status === "RUNNING"
                    && r.before.repository === harness.repo && r.before.commitCreateWitness === undefined
                    && r.before.amendSigningDefault === undefined
                    && r.metadata.arguments[0] === harness.message && r.metadata.arguments[1] === (harness.amend ? "1" : "0")),
                    "read actual checkpoint BEFORE; historical message retained but no new witness field")) return;
            const forged = Object.assign({}, pending.ticket, {operationId: id, acknowledged: true});
            changesService.receiveDeferredReceipt(Object.assign({}, forged,
                {action: harness.amend ? "commit-create" : "commit-amend"}));
            changesService.receiveDeferredReceipt(Object.assign({}, forged, {epoch: pending.ticket.epoch + 1}));
            if (!harness.require(changesService.deferredMutationPending === pending && changesService.actionExitCode < 0,
                    "wrong type and stale epoch do not dispatch Commit")) return;
            harness.before = true;
            if (harness.condition === "epoch" || harness.condition === "amend-epoch") {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoPath = harness.repo;
            } else if (harness.condition === "message" || harness.condition === "amend-message") {
                changesService.pendingArguments = ["not approved", harness.amend ? "1" : "0", "", "0"];
            } else if (harness.condition === "index" || harness.condition === "amend-index") {
                externalGit.exec(["git", "-C", harness.repo, "add", "--", "other.txt"]);
            } else if (harness.condition === "head" || harness.condition === "amend-head") {
                externalGit.exec(["git", "-C", harness.repo, "symbolic-ref", "HEAD", "refs/heads/other-head"]);
            } else if (harness.condition === "amend-oid") {
                externalGit.exec(["git", "-C", harness.repo, "update-ref", "refs/heads/main",
                    Quickshell.env("GIT_COMMIT_FIXTURE_PRIOR_PARENT")]);
            } else if (harness.condition === "amend-sign-toggle") {
                externalGit.exec(["git", "-C", harness.repo, "config", "commit.gpgSign", "false"]);
            }
        }

        function onJournalReceipt(receipt) {
            if (!harness.interleaves) return;
            if (receipt.phase === "BEFORE" && !harness.mutationFinished)
                harness.heldBefore = receipt;
            else
                delayedReceipt.journalReceipt(receipt);
        }

        function onOperationFinished(id, success, record) {
            const pending = changesService.deferredMutationPending;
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
                "after-fail": "Git subprocess succeeded; AFTER journal save unconfirmed",
                "amend-replace": "AMENDED HEAD", "amend-preserve": "AMENDED HEAD", "amend-noverify": "AMENDED HEAD",
                "amend-detached": "AMENDED HEAD",
                "amend-epoch": "COMMIT CANCELLED", "amend-message": "COMMIT CANCELLED",
                "amend-index": "HEAD, INDEX OR SIGNING POLICY CHANGED",
                "amend-head": "HEAD, INDEX OR SIGNING POLICY CHANGED",
                "amend-oid": "HEAD, INDEX OR SIGNING POLICY CHANGED",
                "amend-sign-toggle": "HEAD, INDEX OR SIGNING POLICY CHANGED",
                "amend-old-preview": "AMEND DISPLAYED HEAD OR BRANCH CHANGED",
                "amend-before-fail": "JOURNAL RECORD COULD NOT START",
                "amend-after-fail": "Git subprocess succeeded; AFTER journal save unconfirmed",
                "amend-sign-refusal": "failed to sign", "amend-hook-refusal": "fixture hook refused"
            }[harness.condition];
            if (!harness.require(action === "COMMIT" && expected && detail.includes(expected)
                    && success === !harness.negative && harness.before === !harness.noBefore
                    && harness.terminal === !(harness.noBefore || ["after-fail", "amend-after-fail"].includes(harness.condition)),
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
            if (harness.amend && !harness.inspectionRequested) {
                harness.inspectionRequested = true;
                harness.require(changesService.refresh(), "inspect real current amend target as the Changes view does");
                return;
            }
            if (harness.amend && changesService.refreshing) return;
            if (harness.bootstrap) {
                if (!harness.require(!changesService.commit(harness.message, true, false, false, false, "", "")
                        && !harness.before && changesService.lastError.includes("AMEND TARGET NOT CURRENT"),
                        "without an approved HEAD no writer ticket or Git launch exists")) return;
                harness.requested = true;
                console.warn("GIT_COMMIT_CREATE_RECEIPT_PASS " + harness.condition);
                Qt.exit(0);
                return;
            }
            if (harness.amend && !harness.require(changesService.amendTargetReady,
                    "an explicitly inspected valid HEAD is eligible")) return;
            if (harness.condition === "amend-old-preview" && !harness.previewChanged) {
                if (!externalGit.running)
                    externalGit.exec(["git", "-C", harness.repo, "symbolic-ref", "HEAD", "refs/heads/other-head"]);
                return;
            }
            harness.requested = true;
            harness.require(changesService.commit(harness.message, harness.amend, false,
                    harness.condition === "empty", harness.condition === "amend-noverify",
                    harness.amend ? changesService.headSha : "",
                    harness.amend ? changesService.currentBranch : "",
                    harness.amend ? changesService.signingDefault : undefined),
                "the actual Changes page Commit/Amend entrypoint requires the explicit request");
        }
    }
}
