import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_JOURNAL_FIXTURE_REPO")
    readonly property bool expectSaveRefusal: Quickshell.env("GIT_JOURNAL_FIXTURE_SAVE_FAIL") === "1"
    readonly property bool verifyOnly: Quickshell.env("GIT_JOURNAL_FIXTURE_VERIFY") === "1"
    readonly property string action: Quickshell.env("GIT_JOURNAL_FIXTURE_ACTION") || "pull"
    readonly property bool tracking: action === "track-checkout"
    readonly property bool pushing: action === "push"
    readonly property bool switchPushTarget: condition === "push-target-switch"
    readonly property bool switchPushSource: condition === "push-source-switch"
    readonly property bool switchPushRoute: condition === "push-route-switch"
    readonly property bool switchPushTip: condition === "push-tip-switch"
    readonly property bool pushDiverged: condition === "push-diverged"
    readonly property bool pushRefused: switchPushRoute || switchPushTip || pushDiverged
    readonly property bool fullCheckpoint: tracking || pushing
    readonly property string trackTarget: Quickshell.env("GIT_JOURNAL_FIXTURE_TRACK_TARGET") || "origin/fixture-track"
    readonly property bool switchTrackTarget: condition === "track-target-switch"
    readonly property bool switchTrackMode: condition === "track-mode-switch"
    readonly property bool switchPullMode: condition === "pull-mode-switch"
    readonly property string condition: Quickshell.env("GIT_JOURNAL_FIXTURE_CONDITION")
    readonly property bool trackFails: tracking && (condition === "track-dirty" || condition === "track-duplicate" || condition === "track-missing")
    readonly property bool cancelsReceipt: switchBeforeReceipt || switchTrackTarget || switchTrackMode || switchPullMode || switchPushTarget || switchPushSource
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

    FileView {
        id: pushFixtureFile
        path: ""
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaved: harness.pushFixtureSaved = true
    }
    property bool pushFixtureSaved: false

    function journalEvidenceMatches(record) {
        if (!record || record.kind !== harness.kind || !record.before || !record.after)
            return false;
        if (harness.pushing) {
            if (record.before.snapshotProfile !== "FULL" || record.after.snapshotProfile !== "FULL"
                    || record.metadata.target !== "origin/publish-target"
                    || record.metadata.localTarget !== "publish-source"
                    || record.metadata.processAction !== "push"
                    || record.recoveryClass !== "EVIDENCE_ONLY"
                    || record.before.pushRouteDigest !== undefined || record.after.pushRouteDigest !== undefined)
                return false;
            return harness.pushRefused || record.after.branchUpstreams.some(
                r => r.branch === "publish-source" && r.upstream === "origin/publish-target");
        }
        if (harness.tracking) {
            if (record.before.snapshotProfile !== "FULL" || record.after.snapshotProfile !== "FULL"
                    || record.metadata.target !== harness.trackTarget
                    || record.metadata.processAction !== "track-checkout")
                return false;
            return harness.trackFails
                ? record.before.branch === record.after.branch && record.before.head === record.after.head
                : record.before.branch === "main" && record.after.branch === harness.trackTarget.split("/").slice(1).join("/")
                    && record.before.head !== record.after.head
                    && record.after.branchUpstreams.some(r => r.branch === record.after.branch && r.upstream === harness.trackTarget);
        }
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
            saved.path = Quickshell.dataDir + (harness.fullCheckpoint
                ? "/git-operation-journal.json" : "/git-operation-journal-delta.json");
            const evidence = JSON.parse(saved.text() || "{}");
            const persisted = harness.fullCheckpoint ? evidence.entries : evidence.records;
            harness.checkedBefore = harness.require(Array.isArray(persisted)
                && persisted.some(r => r.id === id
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
            if (harness.switchPushTarget)
                gitService.selectedRemoteBranch = "origin/wrong-target";
            if (harness.switchPushSource)
                gitService.selectedLocalBranch = "main";
            if (harness.switchPushRoute || harness.switchPushTip) {
                // These files and values are generated by the harness and
                // never resolve outside its throwaway repository.
                pushFixtureFile.path = harness.repo + (harness.switchPushRoute
                    ? "/.git/config" : "/.git/refs/heads/publish-source");
                const original = pushFixtureFile.text();
                const updated = harness.switchPushRoute
                    ? original.replace('[remote "origin"]\n', '[remote "origin"]\n\tpushurl = '
                        + Quickshell.env("GIT_JOURNAL_FIXTURE_REDIRECT") + "\n")
                    : Quickshell.env("GIT_JOURNAL_FIXTURE_PREVIOUS_OID") + "\n";
                if (!harness.require(original && updated !== original, "private mutation between BEFORE save and dispatch")) return;
                pushFixtureFile.setText(updated);
                if (!harness.require(harness.pushFixtureSaved, "private config/ref mutation acknowledged")) return;
            }
            if (harness.switchTrackTarget)
                gitService.selectedRemoteBranch = "origin/injected-target";
            if (harness.switchTrackMode)
                gitService.localTrackCheckoutMode = false;
            if (harness.switchPullMode)
                gitService.pullMode = "merge";
            if (harness.switchBeforeReceipt) {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoRoot = gitService.repoPath;
            }
        }
        function onOperationFinished(id, success, record) {
            const pending = gitService.pendingSyncJournalReceipt;
            if (!harness.require(gitService.actionBusy && pending
                        && pending.ticket.phase === (harness.cancelsReceipt ? "CANCEL" : "AFTER"),
                    "terminal save does not unlock until its deferred matching receipt")) return;
            if (harness.cancelsReceipt) {
                harness.done = harness.require(!success && id === harness.receiptId
                    && record.repository === harness.repo && record.status === "FAILED"
                    && record.detail.includes(harness.action.toUpperCase() + " CANCELLED BEFORE GIT"),
                    "stale success receipt terminalizes only the original BEFORE");
                return;
            }
            harness.done = harness.require(success === !(harness.fetchFails || harness.trackFails || harness.pushRefused) && harness.checkedBefore && id === harness.receiptId
                && record.status === (harness.fetchFails || harness.trackFails || harness.pushRefused ? "FAILED" : "COMPLETE")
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
                if (harness.tracking) {
                    if (!harness.require(gitService.selectTrackCheckoutRemote(), "select original explicit mode")) return;
                    gitService.selectedRemoteBranch = harness.trackTarget;
                }
                if (harness.pushing) {
                    gitService.selectedLocalBranch = "publish-source";
                    gitService.selectedRemoteBranch = "origin/publish-target";
                }
                gitService.runSyncAction(harness.tracking ? "pull" : harness.action);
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
            if (harness.cancelsReceipt) {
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
            if (harness.pushRefused) {
                const marker = harness.switchPushRoute ? "CONFIGURED PUSH ROUTE CHANGED"
                    : harness.switchPushTip ? "SOURCE BRANCH TIP CHANGED" : "[rejected]";
                if (!harness.require(harness.done && (harness.pushDiverged || harness.pushFixtureSaved)
                        && gitService.actionExitCode !== 0
                        && gitService.actionOutput.includes(marker),
                        "actual child refuses changed push route or tip before Git push")) return;
                console.warn("GIT_JOURNAL_CLIENT_PUSH_REFUSED_PASS");
                Qt.exit(0);
                return;
            }
            if (harness.trackFails) {
                const marker = harness.condition === "track-dirty" ? "LIVE checkout is dirty"
                    : harness.condition === "track-duplicate" ? "local branch already exists" : "remote branch not found";
                if (!harness.require(harness.done && gitService.actionExitCode !== 0
                        && gitService.actionOutput.includes(marker),
                        "existing checkout gate refuses and records exact failed terminal evidence")) return;
                console.warn("GIT_JOURNAL_CLIENT_TRACK_REFUSED_PASS");
                Qt.exit(0);
                return;
            }
            if (harness.tracking && !harness.require(!gitService.localTrackCheckoutMode,
                    "successful checkout leaves explicit track mode only after terminal acknowledgment")) return;
            if (!harness.require(harness.done && gitService.actionExitCode === 0,
                    "UI's exact Pull path finished cleanly")) return;
            console.warn("GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS");
            Qt.exit(0);
        }
    }
}
