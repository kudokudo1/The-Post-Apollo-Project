import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_STASH_FIXTURE_REPO")
    readonly property string condition: Quickshell.env("GIT_STASH_FIXTURE_CONDITION")
    readonly property string mode: Quickshell.env("GIT_STASH_FIXTURE_MODE")
    readonly property string title: "Exact approved stash"
    readonly property bool creates: ["all", "keep-index", "staged", "staged-unrelated", "staged-exact", "after-fail"].includes(condition)
    readonly property bool cancelled: condition === "stale-mode" || condition === "stale-epoch"
    readonly property bool noBefore: ["before-fail", "symlink", "staged-symlink", "special", "too-large", "masked", "sparse", "nested"].includes(condition)
    readonly property bool hardReject: noBefore && condition !== "before-fail"
    property string evidencePath: ""
    property bool started: false
    property bool finished: false
    property bool durableBegin: false
    property bool durableTerminal: false
    property bool didChangeFixture: false
    property int ticks: 0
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

    // This fixture's stack/index races defer only receipt delivery, after
    // the real owner saved BEFORE. The forwarding object owns no storage.
    QtObject {
        id: delayedReceipt
        readonly property string storageError: operationJournalService.storageError
        signal journalReceipt(var receipt)
        function requestStashCreateJournal(phase, repo, epoch, id, snap, meta, detail, success) {
            return operationJournalService.requestStashCreateJournal(phase, repo, epoch, id, snap, meta, detail, success);
        }
    }

    FileView { id: evidence; path: ""; blockLoading: true; printErrors: false }
    FileView {
        id: externalFile
        path: ""
        blockWrites: true
        blockLoading: true
        printErrors: false
        onSaved: harness.didChangeFixture = true
    }
    FileView {
        id: startGate
        path: Quickshell.env("GIT_STASH_FIXTURE_GO")
        blockLoading: true
        printErrors: false
    }
    Process {
        id: externalGit
        onExited: function(code, status) {
            if (!harness.require(code === 0, "independent fixture-only git changes exact state")) return;
            harness.didChangeFixture = true;
            if (harness.heldBefore)
                delayedReceipt.journalReceipt(harness.heldBefore);
        }
    }

    function require(ok, detail) {
        if (!ok) {
            console.error("GIT_STASH_CREATE_FIXTURE_FAIL " + detail + " // " + changesService.lastError);
            Qt.exit(1);
        }
        return ok;
    }
    Component.onCompleted: {
        evidencePath = Quickshell.dataDir + "/git-operation-journal.json";
        console.warn("GIT_STASH_CREATE_DATA " + Quickshell.dataDir);
    }

    Connections {
        target: operationJournalService
        function onOperationStarted(id, record) {
            const pending = changesService.deferredMutationPending;
            if (!harness.require(changesService.actionBusy && changesService.actionExitCode < 0
                    && pending && pending.ticket.phase === "BEFORE",
                    "no stash command launched before durable matching receipt")) return;
            evidence.path = harness.evidencePath;
            const checkpoint = JSON.parse(evidence.text() || "{}");
            if (!harness.require(Array.isArray(checkpoint.entries) && checkpoint.entries.some(r => r.kind === "CHANGES/STASH"
                    && r.id === id && r.status === "RUNNING" && r.repository === harness.repo
                    && r.before.stashCreateWitness === undefined
                    && r.metadata.arguments[0] === harness.title && r.metadata.arguments[1] === harness.mode),
                    "original format/arguments in fresh durable BEFORE but no admission digest")) return;
            const forged = Object.assign({}, pending.ticket, {operationId: id, acknowledged: true});
            changesService.receiveDeferredReceipt(Object.assign({}, forged, {action: "commit-amend"}));
            changesService.receiveDeferredReceipt(Object.assign({}, forged, {epoch: pending.ticket.epoch + 1}));
            if (!harness.require(changesService.deferredMutationPending === pending && changesService.actionExitCode < 0,
                    "wrong operation kind or selection epoch does not run Git")) return;
            harness.durableBegin = true;
            if (harness.condition === "stale-mode") {
                changesService.pendingArguments = [harness.title, "keep-index", "", ""];
            } else if (harness.condition === "stale-epoch") {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoPath = harness.repo;
            } else if (harness.condition === "raw-untracked" || harness.condition === "staged-unrelated") {
                externalFile.path = harness.repo + "/untracked.txt";
                externalFile.setText("raw original\r\n");
                harness.require(harness.didChangeFixture, "private raw worktree byte change acknowledged");
            } else if (harness.condition === "stack") {
                externalGit.exec(["git", "-C", harness.repo, "update-ref", "refs/stash",
                    Quickshell.env("GIT_STASH_FIXTURE_OTHER_REF")]);
            } else if (harness.condition === "index") {
                externalGit.exec(["git", "-C", harness.repo, "add", "--", "untracked.txt"]);
            } else if (harness.condition === "head") {
                externalGit.exec(["git", "-C", harness.repo, "symbolic-ref", "HEAD", "refs/heads/external-branch"]);
            }
        }

        function onJournalReceipt(receipt) {
            if (!["stack", "index", "head"].includes(harness.condition)) return;
            if (receipt.phase === "BEFORE" && !harness.didChangeFixture)
                harness.heldBefore = receipt;
            else
                delayedReceipt.journalReceipt(receipt);
        }

        function onOperationFinished(id, success, record) {
            const pending = changesService.deferredMutationPending;
            if (!harness.require(changesService.actionBusy && !harness.finished && pending
                    && pending.ticket.phase === (harness.cancelled ? "CANCEL" : "AFTER"),
                    "Stash UI waits for physical terminal record before completing")) return;
            harness.durableTerminal = harness.require(success === harness.creates
                && record.status === (success ? "COMPLETE" : "FAILED")
                && record.after.stashCreateWitness === undefined && record.repository === harness.repo,
                "same physical owner closes the exact original stash record");
        }
    }

    Connections {
        target: changesService
        function onActionFinished(action, success, detail) {
            const verdicts = {
                "all": "STASHED", "keep-index": "STASHED", "staged": "STASHED", "staged-unrelated": "STASHED", "staged-exact": "STASHED",
                "stale-mode": "STASH CANCELLED", "stale-epoch": "STASH CANCELLED",
                "raw-untracked": "GIT", "index": "GIT", "head": "GIT", "stack": "GIT",
                "before-fail": "JOURNAL RECORD COULD NOT START",
                "after-fail": "Git subprocess succeeded; AFTER journal save unconfirmed",
                "no-staged": "NO_STASH", "clean": "WORKTREE CLEAN",
                "symlink": "STASH STATE NOT VERIFIED", "special": "STASH STATE NOT VERIFIED",
                "staged-symlink": "STASH EVIDENCE NOT VERIFIED", "sparse": "STASH STATE NOT VERIFIED",
                "nested": "STASH STATE NOT VERIFIED",
                "too-large": "STASH STATE NOT VERIFIED", "masked": "STASH STATE NOT VERIFIED"
            };
            const found = verdicts[harness.condition] === "GIT"
                ? detail.includes("HEAD, INDEX, FILES OR STACK CHANGED")
                : verdicts[harness.condition] === "NO_STASH"
                  ? /No staged changes|NO NEW STASH CREATED/i.test(detail)
                  : detail.includes(verdicts[harness.condition]);
            if (!harness.require(action === "STASH" && found
                    && success === (harness.creates && harness.condition !== "after-fail")
                    && harness.durableBegin === !harness.noBefore
                    && harness.durableTerminal === !(harness.noBefore || harness.condition === "after-fail"),
                    "exact stash outcome " + harness.condition + ": " + detail)) return;
            harness.finished = true;
            console.warn("GIT_STASH_CREATE_RECEIPT_PASS " + harness.condition);
            Qt.exit(0);
        }
    }
    Timer {
        interval: 40
        repeat: true
        running: true
        onTriggered: {
            if (++harness.ticks > 480) {
                harness.require(false, "timed out");
                return;
            }
            if (harness.started) return;
            if (!startGate.text()) {
                startGate.reload();
                return;
            }
            harness.started = true;
            harness.require(changesService.stash(harness.title, harness.mode),
                "same explicit Changes page STASH NOW service entrypoint");
        }
    }
}
