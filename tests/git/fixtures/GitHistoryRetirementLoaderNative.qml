import QtQuick
import QtQuick.Window
import Quickshell

ShellRoot {
    Window {
        id: root
        width: 900; height: 650; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool gitHistoryRetirementCandidate: true
        property bool gitHistoryProgressiveCandidate: true
        property bool gitCanGoBack: false
        property var activeTextEditor: null
        property string activePage: "git"
        property string gitView: "history"
        property int phase: 0
        property int ticks: 0
        property int initialRefreshes: 0

        QtObject { id: gitService; property string repoRoot: "/fixture/repository" }
        QtObject {
            id: historyService
            property string repositoryPath: gitService.repoRoot
            property string selectedRef: "refs/heads/main"
            property string selectedMode: "all"
            property string selectedSha: "abc"
            property string selectedFile: "src/file"
            property var selectedParents: ["parent"]
            property var selectedChildren: []
            property bool refreshing: false
            property bool detailBusy: false
            property bool diffBusy: false
            property bool actionBusy: false
            property bool queryBusy: false
            property bool reflogBusy: false
        }
        component EditorService: QtObject {
            property string repositoryPath: gitService.repoRoot
            property bool previewBusy: false
            property bool executionBusy: false
            property string state: "READY"
            property var plan: []
        }
        EditorService { id: interactiveRebaseService }
        EditorService { id: historyFoldService }
        EditorService { id: historySplitService }
        EditorService { id: historySplitPatchService }
        EditorService { id: historySplitLineService }
        EditorService { id: historyAbsorbService }
        QtObject {
            id: interactiveRebaseSessionService
            property string repositoryPath: gitService.repoRoot
            property bool active: false
            property bool busy: false
            property bool refreshing: false
            property string state: "NONE"
        }

        component GitHistoryView: Item {
            id: root
            property var gitService
            property var historyService
            property var interactiveRebaseService
            property var interactiveRebaseSessionService
            property var historyFoldService
            property var historySplitService
            property var historySplitPatchService
            property var historySplitLineService
            property var historyAbsorbService
            property var keyboardHost
            property bool retirementReconstruction: false
            property bool initialRefreshExternallyOwned: false
            property string subMode: "log"
            property bool editingSurfaceVisited: false
            onSubModeChanged: if (subMode === "rebase" || subMode === "surgery") editingSurfaceVisited=true
            property string armedAction: ""
            property string pendingScopeRef: ""
            property string selectedQuerySha: ""
            property string selectedReflogSha: ""
            property string selectedReflogSelector: ""
            property string selectedReflogSubject: ""
            property bool selectedReflogReachable: false
            property bool selectedReflogIsHead: false
            property string resetMode: "mixed"
            property string searchQuery: ""
            property string selectedCommitRefs: ""
            property string inspectorMode: "detail"
            property int ancestryParentIndex: 0
            property int ancestryChildIndex: 0
            signal changesRequested(string path)
            signal branchesRequested(string branch, string sha)
            signal blameRequested(string path, string revision)
            function syncScopeIndex(ref) {}
            QtObject { id: searchInput; property string text: "" }
            QtObject { id: queryPathInput; property string text: "" }
            QtObject { id: queryAuthorInput; property string text: "" }
            QtObject { id: queryMessageInput; property string text: "" }
            QtObject { id: querySinceInput; property string text: "" }
            QtObject { id: queryUntilInput; property string text: "" }
            QtObject { id: queryRangeInput; property string text: "" }
            QtObject { id: recoveryBranchInput; property string text: "" }
            QtObject { id: branchNameInput; property string text: "" }
            QtObject { id: tagNameInput; property string text: "" }
            // EXACT_STATE_FUNCTIONS
            Component.onCompleted: {
                if (!retirementReconstruction && !initialRefreshExternallyOwned)
                    keyboardHost.initialRefreshes++;
            }
        }
        Item { id: gitModeButtonRow; height: 50; anchors.bottom: parent.bottom }
        // EXACT_LOADER
        function openChangesForPath(path) {}
        function openBranchesForContext(branch,sha) {}
        function openBlameForPath(path,revision,line) {}
        function require(ok,message) {
            if (!ok) { console.error("HISTORY_RETIREMENT_FAIL // "+message);Qt.exit(1); }
            return ok;
        }
        Timer {
            interval: 100; repeat: true; running: true
            onTriggered: {
                if (++root.ticks>120) { root.require(false,"timeout phase "+root.phase);return; }
                const loader=gitHistoryViewLoader;
                const view=loader.item;
                if (root.phase===0) {
                    if (!root.require(!view,"initially dormant")) return;
                    root.menuOpen=true;
                    if (!root.require(loader.active && loader.asynchronous,"progressive demand")) return;
                    root.menuOpen=false;root.menuOpen=true;
                    const immediate=loader.ensureLoaded();
                    if (!root.require(immediate && immediate===loader.item && !loader.asynchronous,"synchronous fallback")) return;
                    root.phase=1;
                } else if (root.phase===1) {
                    if (!view) return;
                    if (!root.require(view.gitService===gitService && view.historyService===historyService
                        && view.interactiveRebaseService===interactiveRebaseService
                        && view.historyAbsorbService===historyAbsorbService
                        && root.initialRefreshes===1,"correct services and cold refresh")) return;
                    view.searchQuery="fixture filter";view.inspectorMode="file";view.selectedCommitRefs="HEAD";
                    historyService.detailBusy=true;root.menuOpen=false;root.phase=2;
                } else if (root.phase===2) {
                    if (!root.require(view && !view.visible,"busy page retained")) return;
                    historyService.detailBusy=false;root.phase=3;
                } else if (root.phase===3) {
                    if (view) return;
                    if (!root.require(loader.retainedState.searchQuery==="fixture filter","compact state retained")) return;
                    root.menuOpen=true;root.phase=4;
                } else if (root.phase===4) {
                    if (!view) return;
                    if (!root.require(view.searchQuery==="fixture filter" && view.inspectorMode==="file"
                        && view.selectedCommitRefs==="HEAD" && root.initialRefreshes===1,"matching reconstruction without cold refresh")) return;
                    root.menuOpen=false;root.menuOpen=true;
                    if (!root.require(loader.item===view,"rapid reopening")) return;
                    root.phase=5;
                } else if (root.phase===5) {
                    if (!root.require(!!view,"rapid reopen cancelled retirement")) return;
                    root.menuOpen=false;root.phase=6;
                } else if (root.phase===6) {
                    if (view) return;
                    gitService.repoRoot="/fixture/other";
                    root.menuOpen=true;root.phase=7;
                } else if (root.phase===7) {
                    if (!view) return;
                    if (!root.require(view.searchQuery==="" && root.initialRefreshes===2,"different target cold construction")) return;
                    view.subMode="surgery";view.subMode="log";root.menuOpen=false;root.phase=8;
                } else if (root.phase===8) {
                    if (!root.require(view && view.editingSurfaceVisited && root.visible,"visited editor prevents destruction")) return;
                    // Dispose synthetic instance only to exercise default construction.
                    loader.active=false;
                    root.gitHistoryProgressiveCandidate=false;
                    root.gitHistoryRetirementCandidate=false;
                    root.menuOpen=true;root.phase=9;
                } else if (root.phase===9) {
                    if (!root.require(view && !loader.asynchronous && root.visible,"default synchronous construction")) return;
                    root.gitView="control";
                    loader.active=false;
                    loader.contextualRefreshOwned=true;
                    root.gitView="history";
                    const scoped=loader.ensureLoaded();
                    loader.contextualRefreshOwned=false;
                    if (!root.require(scoped && root.initialRefreshes===3,"contextual construction does not scan ALL")) return;
                    root.phase=10;
                } else {
                    if (!root.require(view && !loader.contextualRefreshOwned,"contextual ownership released")) return;
                    console.log("HISTORY_RETIREMENT_PASS");
                    Qt.exit(0);
                }
            }
        }
    }
}
