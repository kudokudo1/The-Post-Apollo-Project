import QtQuick
import QtQuick.Window
import Quickshell

ShellRoot {
    Window {
        id: root
        width: 900; height: 650; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool gitChangesRetirementCandidate: true
        property bool gitChangesProgressiveCandidate: true
        property bool gitCanGoBack: false
        property var activeTextEditor: null
        property string activePage: "git"
        property string gitView: "changes"
        property int phase: 0
        property int ticks: 0
        QtObject { id: gitService; property string repoRoot: "/fixture/repo" }
        QtObject {
            id: changesService
            property string repositoryPath: gitService.repoRoot
            property bool refreshing: false
            property bool actionBusy: false
            property bool previewBusy: false
            property bool hunkBusy: false
            property string operationState: "NONE"
            property int conflictCount: 0
            property string previewPath: "src/file"
            property string previewMode: "combined"
            property var files: [{path:"src/file", unstaged:true, staged:false}]
        }
        QtObject {
            id: changeTransferService
            property string repositoryPath: gitService.repoRoot
            property bool previewBusy: false
            property bool transferBusy: false
            property bool hasPreview: false
        }
        QtObject {
            id: branchWorkspaceService
            property string repositoryPath: gitService.repoRoot
            property bool refreshing: false
            property bool actionBusy: false
        }
        QtObject {
            id: conflictEditorService
            property string repositoryPath: gitService.repoRoot
            property bool loading: false
            property bool busy: false
            property bool loaded: false
            property string state: "READY"
        }
        component GitChangesView: Item {
            id: root
            property var changesService
            property var gitService
            property var transferService
            property var branchWorkspaceService
            property var conflictEditorService
            property var keyboardHost
            property string subMode: "files"
            property bool retirementEditingSurfaceVisited: false
            property bool transferOpen: false
            property string armedAction: ""
            property string pendingFocusPath: ""
            property string selectedPath: ""
            property var selectedFile: null
            property string diffMode: "combined"
            property string hunkMode: "worktree"
            property string selectedStashRef: ""
            property string stashMode: "all"
            property bool stashRestoreIndex: false
            property int selectedHunkIndex: -1
            property int selectedLineIndex: -1
            property bool commitAmend: false
            property bool commitSign: false
            property bool commitAllowEmpty: false
            property bool commitNoVerify: false
            property alias draft: commitInput.text
            property alias localTransferBusy: lineTransferService.transferBusy
            signal historyRequested(string path)
            QtObject { id: commitInput; property string text: "" }
            QtObject {
                id: lineTransferService
                property string repositoryPath: root.gitService ? root.gitService.repoRoot : ""
                property bool previewBusy: false
                property bool transferBusy: false
                property bool hasPreview: false
                property string processPhase: ""
                property string pendingJournalId: ""
            }
            // EXACT_STATE_FUNCTIONS
        }
        Item { id: gitModeButtonRow; height: 50; anchors.bottom: parent.bottom }
        // EXACT_LOADER
        function openHistoryForPath(path) {}
        function require(ok,message) {
            if (!ok) { console.error("CHANGES_RETIREMENT_FAIL // "+message); Qt.exit(1); }
            return ok;
        }
        Timer {
            interval: 100; repeat: true; running: true
            onTriggered: {
                if (++root.ticks>120) { root.require(false,"timeout "+root.phase); return; }
                const loader=gitChangesViewLoader;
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
                    if (!root.require(view.changesService===changesService && view.gitService===gitService
                        && view.transferService===changeTransferService && view.branchWorkspaceService===branchWorkspaceService
                        && view.conflictEditorService===conflictEditorService,"service identities")) return;
                    view.selectedPath="src/file"; view.selectedFile=changesService.files[0];
                    changesService.actionBusy=true; root.menuOpen=false; root.phase=2;
                } else if (root.phase===2) {
                    if (!root.require(view && !view.visible,"busy retained")) return;
                    changesService.actionBusy=false; root.phase=3;
                } else if (root.phase===3) {
                    if (view) return;
                    if (!root.require(loader.retainedState.selectedPath==="src/file","snapshot")) return;
                    root.menuOpen=true; root.phase=4;
                } else if (root.phase===4) {
                    if (!view) return;
                    if (!root.require(view.selectedPath==="src/file" && view.selectedFile.path==="src/file","restore")) return;
                    view.draft="unfinished"; root.menuOpen=false; root.phase=5;
                } else if (root.phase===5) {
                    if (!root.require(view && view.draft==="unfinished","draft retained")) return;
                    root.menuOpen=true; view.draft=""; view.localTransferBusy=true; root.menuOpen=false; root.phase=6;
                } else if (root.phase===6) {
                    if (!root.require(view && view.localTransferBusy,"local transfer retained")) return;
                    root.menuOpen=true; view.localTransferBusy=false;
                    root.menuOpen=false; root.menuOpen=true; root.phase=7;
                } else if (root.phase===7) {
                    if (!root.require(!!view,"rapid reopen")) return;
                    root.menuOpen=false; root.phase=8;
                } else if (root.phase===8) {
                    if (view) return;
                    gitService.repoRoot="/fixture/other"; root.menuOpen=true; root.phase=9;
                } else if (root.phase===9) {
                    if (!view) return;
                    if (!root.require(view.selectedPath==="","different repo refused")) return;
                    // Reset demand before disposing the synthetic instance.
                    root.menuOpen=false;
                    root.gitView="control";
                    loader.active=false;
                    root.gitChangesProgressiveCandidate=false;
                    root.gitChangesRetirementCandidate=false;
                    root.gitView="changes";
                    root.menuOpen=true; root.phase=10;
                } else if (root.phase===10) {
                    if (!root.require(view && !loader.asynchronous && root.visible,"default synchronous construction")) return;
                    root.menuOpen=false; root.phase=11;
                } else {
                    if (!root.require(loader.item && root.visible,"legacy retention")) return;
                    console.log("CHANGES_RETIREMENT_PASS"); Qt.exit(0);
                }
            }
        }
    }
}
