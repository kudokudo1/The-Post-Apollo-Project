import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_JOURNAL_FIXTURE_REPO")
    readonly property bool expectSaveRefusal: Quickshell.env("GIT_JOURNAL_FIXTURE_SAVE_FAIL") === "1"
    readonly property bool verifyOnly: Quickshell.env("GIT_JOURNAL_FIXTURE_VERIFY") === "1"
    property string receiptId: ""
    property int elapsedTicks: 0
    property bool requested: false
    property bool checkedBefore: false
    property bool done: false
    readonly property bool switchBeforeReceipt: Quickshell.env("GIT_JOURNAL_FIXTURE_CONDITION") === "switch"
    readonly property bool expectAfterSaveRefusal: Quickshell.env("GIT_JOURNAL_FIXTURE_CONDITION") === "after-fail"
    readonly property bool switchBeforeSnapshot: Quickshell.env("GIT_JOURNAL_FIXTURE_CONDITION") === "snapshot-switch"
    readonly property bool earlyControl: Quickshell.env("GIT_JOURNAL_FIXTURE_CONDITION") === "early"
    property int forgedBeforeRefusals: 0

    GitRepositorySnapshotService { id: snapshot; repositoryPath: harness.repo }
    GitService {
        id: gitService
        operationJournal: operationJournalService
        snapshotService: snapshot
        discoverOnStartup: false
        repoPath: harness.repo
        repoRoot: harness.repo
        repoIsLocal: true
        branch: "main"
        upstream: "origin/main"
        selectedLocalBranch: "main"
        selectedLocalUpstream: "origin/main"
    }

    Component.onCompleted: console.warn("GIT_JOURNAL_CLIENT_PULL_DATA " + Quickshell.dataDir)

    // EXACT_PRODUCTION_CLIENT
    FileView {
        id: saved
        path: ""
        blockLoading: true
        printErrors: false
    }

    function require(ok, label) {
        if (!ok) {
            console.error("GIT_JOURNAL_CLIENT_PULL_FAIL // " + label + " // " + gitService.actionOutput);
            Qt.exit(1);
        }
        return ok;
    }

    Connections {
        target: operationJournalService
        function onOperationStarted(id, record) {
            // Runs while GitService is still waiting on its BEGIN return.
            if (!harness.require(gitService.actionStage !== "RUNNING" && record.status === "RUNNING",
                    "no Git process launched before journal signal")) return;
            harness.receiptId = id;
            saved.path = Quickshell.dataDir + "/git-operation-journal-delta.json";
            const evidence = JSON.parse(saved.text() || "{}");
            harness.checkedBefore = harness.require(Array.isArray(evidence.records)
                && evidence.records.some(r => r.id === id
                    && r.status === "RUNNING" && r.before.repository === harness.repo),
                "fresh native disk read proves durable BEFORE before Git launch");
            const pending = gitService.pendingPullJournalReceipt;
            if (!harness.require(pending && pending.ticket.phase === "BEFORE", "deferred BEFORE still pending despite inline save")) return;
            // Same request ID and operation ID, but wrong epoch: must not start Git.
            gitService.receivePullJournalReceipt({requestId: pending.ticket.requestId,
                phase: "BEFORE", repository: pending.ticket.repository,
                epoch: pending.ticket.epoch + 1, operationId: id, acknowledged: true});
            if (!harness.require(gitService.pendingPullJournalReceipt === pending
                    && gitService.actionStage === "PREPARING",
                    "forged/late epoch receipt cannot consume live ticket")) return;
            ++harness.forgedBeforeRefusals;
            if (harness.switchBeforeReceipt) {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoRoot = gitService.repoPath;
            }
        }
        function onOperationFinished(id, success, record) {
            const pending = gitService.pendingPullJournalReceipt;
            if (!harness.require(gitService.actionBusy && pending
                        && pending.ticket.phase === (harness.switchBeforeReceipt ? "CANCEL" : "AFTER"),
                    "terminal save does not unlock until its deferred matching receipt")) return;
            if (harness.switchBeforeReceipt) {
                harness.done = harness.require(!success && id === harness.receiptId
                    && record.repository === harness.repo && record.status === "FAILED"
                    && record.detail.includes("PULL CANCELLED BEFORE GIT"),
                    "stale success receipt terminalizes only the original BEFORE");
                return;
            }
            harness.done = harness.require(success && harness.checkedBefore && id === harness.receiptId
                && record.kind === "CONTROL/PULL" && record.status === "COMPLETE"
                && record.before.head !== record.after.head,
                "same owner returned durable terminal receipt after real local Pull");
        }
    }

    Timer {
        interval: 40; repeat: true; running: true
        onTriggered: {
            if (++harness.elapsedTicks > 300) {
                harness.require(false, "timeout");
                return;
            }
            if (harness.verifyOnly) {
                if (!harness.require(operationJournalService.ensureLoaded(), "fresh owner loaded checkpoint and sidecar")) return;
                const records = operationJournalService.reviewRows();
                const row = records.find(r => r.kind === "CONTROL/PULL");
                const record = row && operationJournalService.reviewRecordAt(row.sourceIndex, row.id);
                if (!harness.require(record && record.status === "COMPLETE"
                        && record.before.head !== record.after.head,
                        "reopen reads the exact saved terminal evidence")) return;
                console.warn("GIT_JOURNAL_CLIENT_PULL_FRESH_REPLAY_PASS");
                Qt.exit(0);
                return;
            }
            if (!harness.requested) {
                harness.requested = true;
                if (harness.earlyControl) {
                    gitService.earlyControlIdentity = {path:harness.repo, root:harness.repo,
                        branch:"main", upstream:"origin/main", epoch:gitService.repoSelectionEpoch};
                    if (!harness.require(!!gitService.earlyPullTarget,
                            "known early branch/upstream with no model scan")) return;
                }
                gitService.runSyncAction("pull");
                if (harness.earlyControl && !harness.require(!!gitService.pendingEarlyPull,
                        "native call took the pre-map Pull path")) return;
                if (harness.switchBeforeSnapshot) {
                    gitService.repoPath = harness.repo + "-other";
                    gitService.repoPath = harness.repo;
                }
                return;
            }
            if (gitService.actionBusy) return;
            if (harness.switchBeforeSnapshot) {
                if (!harness.require(!harness.receiptId && gitService.actionExitCode !== 0
                        && gitService.syncCommandStartedMs === 0
                        && gitService.actionOutput.includes("PULL REPOSITORY OR TARGET CHANGED"),
                        "A to B to A during BEFORE snapshot cannot reuse old selection epoch")) return;
                console.warn("GIT_JOURNAL_CLIENT_PULL_SNAPSHOT_EPOCH_PASS");
                Qt.exit(0);
                return;
            }
            if (harness.switchBeforeReceipt) {
                if (!harness.require(harness.done && harness.forgedBeforeRefusals === 1
                        && gitService.actionExitCode !== 0 && gitService.syncCommandStartedMs === 0
                        && gitService.actionOutput.includes("PULL CANCELLED // REPOSITORY OR TARGET CHANGED"),
                        "repo switch across saved BEGIN receipt never dispatches Git")) return;
                console.warn("GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS");
                Qt.exit(0);
                return;
            }
            if (harness.expectAfterSaveRefusal) {
                if (!harness.require(harness.checkedBefore && !harness.done
                        && gitService.actionExitCode !== 0 && gitService.syncCommandStartedMs > 0
                        && gitService.actionOutput.includes("AFTER journal save unconfirmed"),
                        "actual Git success is not reported as journal-finalized when AFTER save is refused")) return;
                console.warn("GIT_JOURNAL_CLIENT_PULL_AFTER_SAVE_REFUSAL_PASS");
                Qt.exit(0);
                return;
            }
            if (harness.expectSaveRefusal) {
                if (!harness.require(!harness.receiptId && !harness.done && gitService.actionExitCode !== 0
                        && gitService.actionOutput.includes("JOURNAL RECORD COULD NOT START")
                        && operationJournalService.storageError.includes("WRITE FAILED"),
                        "real BEFORE save refusal leaves Git unstarted")) return;
                console.warn("GIT_JOURNAL_CLIENT_PULL_SAVE_REFUSAL_PASS");
                Qt.exit(0);
                return;
            }
            if (!harness.require(harness.done && gitService.actionExitCode === 0,
                    "UI's exact Pull path finished cleanly")) return;
            console.warn("GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS");
            Qt.exit(0);
        }
    }
}
