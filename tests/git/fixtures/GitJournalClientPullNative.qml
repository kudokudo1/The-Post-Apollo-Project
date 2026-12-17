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
        }
        function onOperationFinished(id, success, record) {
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
                gitService.runSyncAction("pull");
                return;
            }
            if (gitService.actionBusy) return;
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
