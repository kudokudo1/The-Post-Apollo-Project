import QtQuick
import Quickshell
import Quickshell.Io
import "services/git"

ShellRoot {
    id: harness
    readonly property string repo: Quickshell.env("GIT_BRANCH_CREATE_FIXTURE_REPO")
    readonly property string condition: Quickshell.env("GIT_BRANCH_CREATE_FIXTURE_CONDITION")
    readonly property string branchName: Quickshell.env("GIT_BRANCH_CREATE_FIXTURE_NAME")
    readonly property string startRef: condition === "ref-moved" ? "starting"
        : condition === "bad-start" ? "not-a-real-start" : "origin/main"
    readonly property bool cancels: condition === "epoch" || condition === "arguments"
    readonly property bool expectsNoBegin: condition === "before-fail" || condition === "bad-start"
    property bool requested: false
    property bool before: false
    property bool auditedTerminal: false
    property bool finished: false
    property bool finishSuccess: false
    property string finishDetail: ""
    property bool fixtureSaved: false
    property int ticks: 0
    property string evidencePath: ""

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
    // EXACT_PRODUCTION_BRANCH_WORKSPACE

    FileView {
        id: evidence
        path: ""
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: startGate
        path: Quickshell.env("GIT_BRANCH_CREATE_FIXTURE_GO")
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: moveStart
        path: ""
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaved: harness.fixtureSaved = true
    }

    function require(ok, message) {
        if (!ok) {
            console.error("GIT_BRANCH_CREATE_RECEIPT_FAIL " + message + " // " + branchWorkspaceService.lastError);
            Qt.exit(1);
        }
        return ok;
    }

    Component.onCompleted: {
        evidencePath = Quickshell.dataDir + "/git-operation-journal.json";
        console.warn("GIT_BRANCH_CREATE_DATA " + Quickshell.dataDir);
    }

    Connections {
        target: operationJournalService
        function onOperationStarted(id, record) {
            const pending = branchWorkspaceService.branchCreatePending;
            if (!harness.require(pending && branchWorkspaceService.actionBusy
                    && branchWorkspaceService.actionExitCode < 0 && pending.ticket.phase === "BEFORE",
                    "native action still blocked when original owner acknowledges BEFORE")) return;
            evidence.path = harness.evidencePath;
            const disk = JSON.parse(evidence.text() || "{}");
            if (!harness.require(Array.isArray(disk.entries) && disk.entries.some(r => r.id === id && r.status === "RUNNING"
                    && r.kind === "BRANCH_WORKSPACE/CREATE" && r.before.repository === harness.repo
                    && r.before.branchCreateStartOid === undefined
                    && r.metadata.source === "GitBranchWorkspaceService"
                    && r.metadata.arguments[0] === harness.branchName
                    && r.metadata.arguments[1] === harness.startRef),
                    "full checkpoint retains exact historical metadata; start admission not persisted")) return;
            const original = pending.ticket;
            const forged = Object.assign({}, original, {operationId: id, acknowledged: true});
            branchWorkspaceService.receiveCreateReceipt(Object.assign({}, forged, {action: "fetch"}));
            branchWorkspaceService.receiveCreateReceipt(Object.assign({}, forged, {epoch: original.epoch + 1}));
            if (!harness.require(branchWorkspaceService.branchCreatePending === pending
                    && branchWorkspaceService.actionExitCode < 0,
                    "wrong-kind and wrong-epoch receipts cannot dispatch branch creation")) return;
            if (!harness.require(operationJournalService.requestSyncJournal("BEFORE", "fetch",
                    harness.repo, original.epoch, "", {repository: harness.repo}, {}, "", false) === null,
                    "another producer cannot acquire the same active request slot")) return;
            harness.before = true;

            if (harness.condition === "epoch") {
                gitService.repoPath = harness.repo + "-other";
                gitService.repoPath = harness.repo;
            } else if (harness.condition === "arguments") {
                branchWorkspaceService.pendingArguments = ["other-unapproved", harness.startRef, ""];
            } else if (harness.condition === "ref-moved") {
                moveStart.path = harness.repo + "/.git/refs/heads/starting";
                moveStart.setText(Quickshell.env("GIT_BRANCH_CREATE_FIXTURE_OTHER_OID") + "\n");
                harness.require(harness.fixtureSaved, "fixture changes only its own loose start ref");
            }
        }

        function onOperationFinished(id, success, record) {
            const pending = branchWorkspaceService.branchCreatePending;
            if (!harness.require(branchWorkspaceService.actionBusy && !harness.finished && pending
                    && pending.ticket.phase === (harness.cancels ? "CANCEL" : "AFTER"),
                    "terminal journal record saved before caller release")) return;
            harness.auditedTerminal = harness.require(
                success === (harness.condition === "success")
                && record.repository === harness.repo
                && record.status === (success ? "COMPLETE" : "FAILED"),
                "terminal receipt reflects exact original operation");
        }
    }

    Connections {
        target: branchWorkspaceService
        function onActionFinished(action, success, detail) {
            harness.finished = true;
            harness.finishSuccess = success;
            harness.finishDetail = detail;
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
            if (!harness.requested) {
                if (Quickshell.env("GIT_BRANCH_CREATE_FIXTURE_GO") && !startGate.text()) {
                    startGate.reload();
                    return;
                }
                harness.requested = true;
                if (!harness.require(branchWorkspaceService.createBranch(harness.branchName, harness.startRef),
                        "same Branch page createBranch entrypoint")) return;
            }
            if (!harness.finished) return;
            const outcome = harness.condition;
            const expected = {
                "epoch": "CREATE CANCELLED", "arguments": "CREATE CANCELLED",
                "bad-start": "DOES NOT RESOLVE TO A COMMIT", "ref-moved": "BRANCH START COMMIT CHANGED",
                "duplicate": "LOCAL BRANCH ALREADY EXISTS", "invalid": "INVALID BRANCH NAME",
                "before-fail": "JOURNAL RECORD COULD NOT START",
                "after-fail": "Git subprocess succeeded; AFTER journal save unconfirmed",
                "success": "CREATED"
            }[outcome];
            if (!harness.require(expected && harness.finishDetail.includes(expected)
                    && harness.finishSuccess === (outcome === "success")
                    && harness.before === !harness.expectsNoBegin
                    && harness.auditedTerminal === (!harness.expectsNoBegin && outcome !== "after-fail"),
                    "correct terminal outcome and checkpoint receipts for " + outcome + ": " + harness.finishDetail)) return;
            console.warn("GIT_BRANCH_CREATE_RECEIPT_PASS " + outcome);
            Qt.exit(0);
        }
    }
}
