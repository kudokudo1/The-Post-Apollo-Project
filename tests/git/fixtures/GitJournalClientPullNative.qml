import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_JOURNAL_FIXTURE_REPO")
    readonly property bool expectSaveRefusal: Quickshell.env("GIT_JOURNAL_FIXTURE_SAVE_FAIL") === "1"
    readonly property bool verifyOnly: Quickshell.env("GIT_JOURNAL_FIXTURE_VERIFY") === "1"
    readonly property string action: Quickshell.env("GIT_JOURNAL_FIXTURE_ACTION") === "fetch" ? "fetch" : "pull"
    readonly property string kind: "CONTROL/" + action.toUpperCase()
    readonly property bool fetchFails: Quickshell.env("GIT_JOURNAL_FIXTURE_CONDITION") === "fetch-failure"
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

    function journalEvidenceMatches(record) {
        if (!record || record.kind !== harness.kind || !record.before || !record.after)
            return false;
        if (harness.action !== "fetch")
            return record.before.head !== record.after.head;
        if (record.before.snapshotProfile !== "REFS_ONLY" || record.after.snapshotProfile !== "REFS_ONLY"
                || record.before.head !== record.after.head)
            return false;
        const original = record.before.refs.find(r => r.ref === "refs/remotes/origin/main");
        const terminal = record.after.refs.find(r => r.ref === "refs/remotes/origin/main");
        return original && terminal && (harness.fetchFails ? original.sha === terminal.sha : original.sha !== terminal.sha);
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
                    && r.status === "RUNNING" && r.kind === harness.kind && r.before.repository === harness.repo),
                "fresh native disk read proves durable BEFORE before Git launch");
            const pending = gitService.pendingSyncJournalReceipt;
            if (!harness.require(pending && pending.ticket.phase === "BEFORE", "deferred BEFORE still pending despite inline save")) return;
            const ticket = pending.ticket;
            const forged = {requestId: ticket.requestId, phase: "BEFORE", action: ticket.action,
                repository: ticket.repository, epoch: ticket.epoch, operationId: id, acknowledged: true};
            // Prove phase/ID agreement cannot compensate for wrong action or selection epoch.
            gitService.receiveSyncJournalReceipt(Object.assign({}, forged, {epoch: ticket.epoch + 1}));
            gitService.receiveSyncJournalReceipt(Object.assign({}, forged,
                {action: ticket.action === "fetch" ? "pull" : "fetch"}));
            if (!harness.require(gitService.pendingSyncJournalReceipt === pending
                    && gitService.actionStage === "PREPARING" && gitService.syncCommandStartedMs === 0,
                    "wrong action and epoch cannot consume the exact BEFORE ticket")) return;
            ++harness.forgedBeforeRefusals;
            if (harness.action === "fetch") {
                // Fetch is repository-wide: branch-map selection changes while waiting
                // for AFTER must not contextualize it as Pull or cancel it.
                gitService.selectedRemoteBranch = "origin/unrelated-on-map";
                gitService.selectedLocalBranch = "unrelated-on-map";
            }
            if (harness.switchBeforeReceipt) {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoRoot = gitService.repoPath;
            }
        }
        function onOperationFinished(id, success, record) {
            const pending = gitService.pendingSyncJournalReceipt;
            if (!harness.require(gitService.actionBusy && pending
                        && pending.ticket.phase === (harness.switchBeforeReceipt ? "CANCEL" : "AFTER"),
                    "terminal save does not unlock until its deferred matching receipt")) return;
            if (harness.switchBeforeReceipt) {
                harness.done = harness.require(!success && id === harness.receiptId
                    && record.repository === harness.repo && record.status === "FAILED"
                    && record.detail.includes(harness.action.toUpperCase() + " CANCELLED BEFORE GIT"),
                    "stale success receipt terminalizes only the original BEFORE");
                return;
            }
            harness.done = harness.require(success === !harness.fetchFails && harness.checkedBefore && id === harness.receiptId
                && record.status === (harness.fetchFails ? "FAILED" : "COMPLETE")
                && harness.journalEvidenceMatches(record),
                "same owner returned exact durable terminal evidence after real local Git");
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
                const row = records.find(r => r.kind === harness.kind && r.status === "COMPLETE");
                const record = row && operationJournalService.reviewRecordAt(row.sourceIndex, row.id);
                if (!harness.require(record && record.status === "COMPLETE"
                        && harness.journalEvidenceMatches(record),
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
                gitService.runSyncAction(harness.action);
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
                        && gitService.actionOutput.includes(harness.action.toUpperCase() + " REPOSITORY OR TARGET CHANGED"),
                        "A to B to A during BEFORE snapshot cannot reuse old selection epoch")) return;
                console.warn("GIT_JOURNAL_CLIENT_PULL_SNAPSHOT_EPOCH_PASS");
                Qt.exit(0);
                return;
            }
            if (harness.switchBeforeReceipt) {
                if (!harness.require(harness.done && harness.forgedBeforeRefusals === 1
                        && gitService.actionExitCode !== 0 && gitService.syncCommandStartedMs === 0
                        && gitService.actionOutput.includes(harness.action.toUpperCase() + " CANCELLED // REPOSITORY OR TARGET CHANGED"),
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
            if (harness.fetchFails) {
                if (!harness.require(harness.done && gitService.actionExitCode !== 0
                        && gitService.syncCommandStartedMs > 0,
                        "real Fetch failure receives durable FAILED AFTER and leaves origin unchanged")) return;
                console.warn("GIT_JOURNAL_CLIENT_FETCH_FAILURE_PASS");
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
