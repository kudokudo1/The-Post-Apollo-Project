import QtQuick
import Quickshell
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GITW_PRIVATE_FIXTURE_REPO")
    readonly property string fault: Quickshell.env("GITW_PRIVATE_FIXTURE_FAULT")
    readonly property string action: Quickshell.env("GITW_PRIVATE_FIXTURE_ACTION") || "pull"
    property bool requested: false
    property bool settled: false
    property int elapsed: 0
    property int receipts: 0
    property double endedAt: 0
    readonly property double initializedAt: Date.now()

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

    // EXACT_PRODUCTION_CLIENT
    Component.onCompleted: console.warn("PRIVATE_FRONTEND_DATA " + Quickshell.dataDir)

    function require(ok, explanation) {
        if (!ok) {
            console.error("PRIVATE_WRITER_FIXTURE_FAIL " + explanation + " " + gitService.actionOutput);
            Qt.exit(1);
        }
        return ok;
    }

    Connections {
        target: operationJournalService
        function onJournalReceipt(receipt) {
            ++harness.receipts;
            console.warn("PRIVATE_FRONTEND_RECEIPT " + receipt.phase + " "
                + receipt.acknowledged + " " + Date.now());
        }
    }

    Timer {
        interval: 35; repeat: true; running: true
        onTriggered: {
            if (++harness.elapsed > 650) {
                harness.require(false, "timeout");
                return;
            }
            const journal = operationJournalService;
            if (!harness.requested && Date.now() - harness.initializedAt < 400) return;
            if (!harness.requested) {
                harness.requested = true;
                if (!harness.require(!journal.ensureLoaded() && !journal.loadRequested
                        && journal.reviewAvailability.includes("HELD") && !journal.reviewRows().length
                        && journal.reviewRecordAt(0, "none") === null
                        && journal.beginOperation("OTHER/WRITE", { repository: harness.repo }, {}) === ""
                        && journal.storageError.includes("NO INLINE FALLBACK"),
                        "history and nonmigrated writers remain held")) return;
                // Mutating the selector after mount cannot create a new
                // backend: the sealed fixture transport must still win.
                journal.writerKind = "INLINE";
                console.warn("PRIVATE_FRONTEND_START " + Date.now());
                if (harness.action === "track-checkout") {
                    if (!harness.require(gitService.selectTrackCheckoutRemote(), "exact Track mode")) return;
                    gitService.selectedRemoteBranch = "origin/fixture-track";
                }
                if (harness.action === "push") {
                    gitService.selectedLocalBranch = "publish-source";
                    gitService.selectedRemoteBranch = "origin/publish-target";
                }
                gitService.runSyncAction(harness.action === "track-checkout" ? "pull" : harness.action);
                return;
            }
            if (!harness.settled) {
                if (gitService.actionBusy) return;
                harness.settled = true;
                harness.endedAt = Date.now();
                if (harness.fault === "" || harness.fault === "replay") {
                    if (!harness.require(gitService.actionExitCode === 0 && harness.receipts === 2
                            && !journal.loadRequested && !journal.reviewRows().length
                            && journal.reviewAvailability.includes("HELD"),
                            "one BEFORE and AFTER receipt; no frontend journal decode")) return;
                    console.warn("PRIVATE_FRONTEND_SETTLED " + harness.endedAt);
                } else {
                    if (!harness.require(gitService.actionExitCode !== 0 && harness.receipts === 1
                            && gitService.syncCommandStartedMs === 0 && !journal.loadRequested
                            && gitService.actionOutput.includes("NO FALLBACK"),
                            "failed/unknown BEFORE cannot launch Git or fall back")) return;
                    console.warn("PRIVATE_FRONTEND_REFUSED " + harness.fault + " " + harness.endedAt);
                }
                return;
            }
            if (Date.now() - harness.endedAt > 2400) {
                console.warn("PRIVATE_WORKER_NATIVE_PASS");
                Qt.exit(0);
            }
        }
    }
}
