import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: h
    readonly property string repo: Quickshell.env("GITW_PRIVATE_FIXTURE_REPO")
    readonly property string mode: Quickshell.env("GITW_PRIVATE_BENCH_MODE")
    readonly property bool realistic: Quickshell.env("GITW_FIXTURE_REALISTIC") === "1"
    readonly property string fault: Quickshell.env("GITW_PRIVATE_BROKER_PULL_FAULT")
    readonly property bool preparedMode: mode === "broker" && Quickshell.env("GITW_FIXTURE_PREPARED_PULL") === "1"
    readonly property string prepFault: Quickshell.env("GITW_PREPARATION_FAULT")
    property bool waitingPreparation: false
    property int pulses: 0
    property int receipts: 0
    property double maxGap: 0
    property double lastPulse: 0
    property double started: 0
    property double finish: 0
    property bool finalizing: false
    property bool refused: false
    property bool beforeAcknowledged: false
    property bool waitingForPssSample: false

    GitRepositorySnapshotService { id: snapshot; repositoryPath: h.repo }
    GitService {
        id: gitService
        operationJournal: operationJournalService
        snapshotService: snapshot
        discoverOnStartup: false
        repoPath: h.repo
        repoRoot: h.repo
        repoIsLocal: true
        branch: "main"
        upstream: "origin/main"
        selectedLocalBranch: "main"
        selectedLocalUpstream: "origin/main"
    }
    // EXACT_PRODUCTION_CLIENT

    FileView {
        id: go
        path: Quickshell.env("GITW_PRIVATE_BENCH_GO")
        printErrors: false
        blockLoading: true
    }
    FileView {
        id: settled
        path: Quickshell.env("GITW_REALISTIC_SETTLED_SAMPLE_GO")
        printErrors: false
        blockLoading: true
    }
    function markPssSampleReady() {
        if (waitingForPssSample) return;
        waitingForPssSample = true;
        console.warn("BROKER_PULL_SETTLED_READY");
    }
    Component.onCompleted: console.warn("BROKER_PULL_FRONT_DATA " + Quickshell.dataDir)
    function require(ok, why) {
        if (!ok) { console.error("BROKER_PULL_FAIL " + why + " " + gitService.actionOutput); Qt.exit(1); }
        return ok;
    }

    Connections {
        target: operationJournalService
        function onJournalReceipt(receipt) {
            ++h.receipts;
            if (receipt.phase === "BEFORE" && receipt.acknowledged === true) h.beforeAcknowledged = true;
            console.warn("BROKER_PULL_RECEIPT " + receipt.phase + " " + receipt.acknowledged + " " + (Date.now()-h.started));
        }
    }

    Timer {
        interval: 15; repeat:true; running:true
        onTriggered: {
            const now = Date.now();
            if (h.started && !h.finish) {
                h.maxGap = Math.max(h.maxGap, now - h.lastPulse);
                ++h.pulses;
            }
            h.lastPulse = now;
            if (!h.started) {
                if (h.mode !== "inline" && !operationJournalService.admitted) return;
                if (!go.text()) { go.reload(); return; }
                h.started = now;
                if (h.preparedMode) {
                    h.waitingPreparation = true;
                    if (!h.require(operationJournalService.prepareFixturePull(),"no-write preparation request")) return;
                    if (h.prepFault === "cancel") revokeTimer.restart();
                    if (h.prepFault === "stale") {
                        gitService.repoPath = h.repo + "-other";
                        gitService.repoPath = h.repo;
                    }
                } else gitService.runSyncAction("pull");
            } else if (h.waitingPreparation && !h.finish) {
                if (operationJournalService.preparationLost) {
                    if (!h.require(h.receipts === 0 && !gitService.actionBusy, "no durable phase or Git on preparation refusal")) return;
                    h.finish = now;
                    if (h.realistic) h.markPssSampleReady();
                    console.warn("BROKER_PULL_STATS " + h.maxGap + " " + (h.finish-h.started) + " " + h.pulses);
                    console.warn("BROKER_PULL_OUTCOME PREP_HELD");
                    if (!h.realistic) Qt.exit(0);
                } else if (operationJournalService.preparationComplete) {
                    h.waitingPreparation = false;
                    if (!h.require(h.receipts === 0 && !operationJournalService.loadRequested, "preparation not a durable ack")) return;
                    console.warn("BROKER_PULL_DURABLE_CLOCK " + (now-h.started));
                    gitService.runSyncAction("pull");
                }
            } else if (!h.finish && !gitService.actionBusy) {
                h.finish = now;
                h.refused = h.fault !== "" || (h.realistic && h.mode === "broker" && gitService.actionExitCode !== 0);
                const afterHeld = h.refused && h.beforeAcknowledged;
                if (!h.require(h.refused ? (gitService.actionExitCode !== 0 && (afterHeld
                        ? (h.realistic && h.receipts === 2 && gitService.actionOutput.includes("AFTER journal save unconfirmed"))
                        : (h.receipts === 1 && gitService.syncCommandStartedMs === 0)))
                        : (gitService.actionExitCode === 0 && h.receipts === 2),
                        "expected real native result and exact durable receipts")) return;
                if (!h.require(h.mode === "inline" ? operationJournalService.loadRequested
                        : (!operationJournalService.isInline() && !operationJournalService.loadRequested
                           && !operationJournalService.reviewRows().length),
                        "frontend must never read journal in broker mode")) return;
                console.warn("BROKER_PULL_STATS " + h.maxGap + " " + (h.finish-h.started) + " " + h.pulses);
                console.warn("BROKER_PULL_OUTCOME " + (h.refused ? (afterHeld ? "AFTER_HELD" : "HELD") : "COMPLETE"));
                if (h.mode === "inline" || h.refused) {
                    if (h.realistic) {
                        if (h.refused) operationJournalService.abortFixtureBroker();
                        h.markPssSampleReady();
                    }
                    else Qt.exit(0);
                } else operationJournalService.release();
            } else if (h.finish && h.waitingForPssSample) {
                if (settled.text()) Qt.exit(0);
                else settled.reload();
            } else if (h.finish && operationJournalService.released) {
                if (h.realistic) h.markPssSampleReady();
                else Qt.exit(0);
            }
        }
    }
    Timer { id: revokeTimer; interval: 75; onTriggered: operationJournalService.revokeFixturePreparation() }
    Timer { interval: h.realistic ? 60000 : 22000; running:true; onTriggered: h.require(false, "deadline") }
}
