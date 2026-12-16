import QtQuick
import QtQuick.Window
import Quickshell

ShellRoot {
    Window {
        id: root
        width: 900; height: 650; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool gitBranchesRetirementCandidate: true
        property bool gitBranchesProgressiveCandidate: true
        property bool gitMapCustodyEnabled: false
        property var sharedMapCustody: null
        property bool gitCanGoBack: false
        property var activeTextEditor: null
        property string activePage: "git"
        property string gitView: "branches"
        property int phase: 0
        property int ticks: 0
        property int clears: 0
        QtObject { id: gitService; property string repoRoot: "/fixture/repo"; property string repoRemoteSlug: "owner/repo" }
        QtObject {
            id: branchWorkspaceService
            property string repositoryPath: gitService.repoRoot
            property bool refreshing: false
            property bool actionBusy: false
            function branchForName(name) { return name==="main" ? {head:"abc"} : null; }
        }
        QtObject { id: branchStackStore; property string repositoryKey: gitService.repoRemoteSlug }
        QtObject {
            id: stackPlanner
            property string repositoryPath: gitService.repoRoot
            property bool busy: false
            property string startBranch: ""
            property var plan: []
            function clear() { root.clears++; }
        }
        QtObject {
            id: stackExecutor
            property string repositoryPath: gitService.repoRoot
            property bool running: false
            property bool armed: false
            property string pendingJournalId: ""
            property string pendingSnapshotRequest: ""
            property string snapshotPhase: ""
            property var armedPlan: []
        }
        QtObject {
            id: stackSubmitService
            property string repositoryPath: gitService.repoRoot
            property bool previewBusy: false
            property bool submitBusy: false
            property bool armed: false
            property string startBranch: ""
            property var plan: []
            property var armedPlan: []
            property string pendingJournalId: ""
            property string pendingSnapshotRequest: ""
            property string snapshotPhase: ""
        }
        component GitBranchesView: Item {
            id: root
            property var gitService
            property var branchWorkspaceService
            property var branchStackStore
            property var stackPlanner
            property var stackExecutor
            property var stackSubmitService
            property var keyboardHost
            property var mapCustodyController
            property bool mapOperatorActive: false
            property string selectedBranch: ""
            property string selectedSha: ""
            property bool retirementRestoring: false
            property bool retirementManagerVisited: false
            property string managementMode: ""
            property string managementMessage: ""
            property string managementArm: ""
            property string pendingFocusBranch: ""
            property string pendingFocusSha: ""
            property string pendingRenameOld: ""
            property string pendingRenameNew: ""
            property string pendingDeleteBranch: ""
            property string pendingCreateName: ""
            property string pendingCreateAnchor: ""
            property string pendingCreateMode: ""
            property string pendingWorkspaceBranch: ""
            property string pendingWorkspaceAnchor: ""
            property string pendingWorkspacePath: ""
            property alias workerIdle: branchMap.retirementWorkerIdle
            signal historyRequested(string branch)
            onSelectedBranchChanged: if (!retirementRestoring) stackPlanner.clear()
            QtObject {
                id: branchMap
                property bool retirementWorkerIdle: true
                property bool busy: false
                property bool faulted: false
                property var activeLease: null
                property var pendingLease: null
                property var pendingResult: null
                property string searchQuery: ""
                property var searchRequest: null
                property var lastMatch: null
                property var viewport: QtObject {
                    property bool readerBusy: false
                    property bool bridgeFaulted: false
                    property real scrollPosition: 0
                    property int laneOffset: 0
                }
            }
            QtObject { id: branchStripFlick; property real contentX: 0; property bool moving: false }
            // EXACT_STATE_FUNCTIONS
        }
        Item { id: gitModeButtonRow; height: 50; anchors.bottom: parent.bottom }
        // EXACT_LOADER
        function openHistoryForBranch(branch) {}
        function require(ok,message) {
            if (!ok) { console.error("BRANCHES_RETIREMENT_FAIL // "+message); Qt.exit(1); }
            return ok;
        }
        Timer {
            interval: 100; repeat: true; running: true
            onTriggered: {
                if (++root.ticks>120) { root.require(false,"timeout "+root.phase); return; }
                const loader=gitBranchesViewLoader;
                const view=loader.item;
                if (root.phase===0) {
                    if (!root.require(!view,"initially dormant")) return;
                    root.menuOpen=true;
                    if (!root.require(loader.active && loader.asynchronous,"progressive demand")) return;
                    root.menuOpen=false; root.menuOpen=true;
                    const immediate=loader.ensureLoaded();
                    if (!root.require(immediate && immediate===loader.item && !loader.asynchronous,"synchronous fallback")) return;
                    root.phase=1;
                } else if (root.phase===1) {
                    if (!view) return;
                    if (!root.require(view.gitService===gitService && view.branchWorkspaceService===branchWorkspaceService
                        && view.branchStackStore===branchStackStore && view.stackPlanner===stackPlanner
                        && view.stackExecutor===stackExecutor && view.stackSubmitService===stackSubmitService,"service identities")) return;
                    view.selectedBranch="main"; view.selectedSha="abc"; view.workerIdle=false;
                    root.menuOpen=false; root.phase=2;
                } else if (root.phase===2) {
                    if (!root.require(view && !view.visible,"worker retained")) return;
                    view.workerIdle=true; root.phase=3;
                } else if (root.phase===3) {
                    if (view) return;
                    if (!root.require(loader.retainedState.selectedBranch==="main","snapshot")) return;
                    root.menuOpen=true; root.phase=4;
                } else if (root.phase===4) {
                    if (!view) return;
                    if (!root.require(view.selectedBranch==="main" && view.selectedSha==="abc" && root.clears===1,"restore without clearing")) return;
                    root.menuOpen=false; root.menuOpen=true; root.phase=5;
                } else if (root.phase===5) {
                    if (!root.require(!!view,"rapid reopen")) return;
                    view.retirementManagerVisited=true; root.menuOpen=false; root.phase=6;
                } else if (root.phase===6) {
                    if (!root.require(view && root.visible,"manager retained")) return;
                    // Dispose synthetic instance only to exercise legacy construction.
                    loader.active=false;
                    root.gitBranchesProgressiveCandidate=false;
                    root.gitBranchesRetirementCandidate=false;
                    root.phase=7;
                } else {
                    if (!root.require(view && !loader.asynchronous && root.visible,"default synchronous retention")) return;
                    console.log("BRANCHES_RETIREMENT_PASS"); Qt.exit(0);
                }
            }
        }
    }
}
