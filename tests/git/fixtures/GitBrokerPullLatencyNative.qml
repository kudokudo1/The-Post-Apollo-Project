import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: h
    readonly property string repo: Quickshell.env("GITW_PRIVATE_FIXTURE_REPO")
    readonly property string mode: Quickshell.env("GITW_PRIVATE_BENCH_MODE")
    readonly property string fault: Quickshell.env("GITW_PRIVATE_BROKER_PULL_FAULT")
    property int pulses: 0
    property int receipts: 0
    property double maxGap: 0
    property double lastPulse: 0
    property double started: 0
    property double finish: 0
    property bool finalizing: false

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
    Component.onCompleted: console.warn("BROKER_PULL_FRONT_DATA " + Quickshell.dataDir)
    function require(ok, why) {
        if (!ok) { console.error("BROKER_PULL_FAIL " + why + " " + gitService.actionOutput); Qt.exit(1); }
        return ok;
    }

    Connections {
        target: operationJournalService
        function onJournalReceipt(receipt) {
            ++h.receipts;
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
                gitService.runSyncAction("pull");
            } else if (!h.finish && !gitService.actionBusy) {
                h.finish = now;
                if (!h.require(h.fault ? (gitService.actionExitCode !== 0 && h.receipts === 1
                                      && gitService.syncCommandStartedMs === 0)
                                    : (gitService.actionExitCode === 0 && h.receipts === 2),
                        "expected real native result and exact durable receipts")) return;
                if (!h.require(h.mode === "inline" ? operationJournalService.loadRequested
                        : (!operationJournalService.isInline() && !operationJournalService.loadRequested
                           && !operationJournalService.reviewRows().length),
                        "frontend must never read journal in broker mode")) return;
                console.warn("BROKER_PULL_STATS " + h.maxGap + " " + (h.finish-h.started) + " " + h.pulses);
                if (h.mode === "inline" || h.fault) Qt.exit(0);
                else operationJournalService.release();
            } else if (h.finish && operationJournalService.released) {
                Qt.exit(0);
            }
        }
    }
    Timer { interval: 22000; running:true; onTriggered: h.require(false, "deadline") }
}
