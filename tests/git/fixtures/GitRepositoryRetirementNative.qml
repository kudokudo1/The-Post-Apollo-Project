import QtQuick
import QtQuick.Window
import Quickshell
import "widgets"

ShellRoot {
    Window {
        id: root
        width: 1200; height: 800; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool gitRepositoryRetirementCandidate: true
        property bool gitRepositoryProgressiveCandidate: true
        property bool gitCanGoBack: false
        property var activeTextEditor: null
        property string activePage: "git"
        property string gitView: "repository"
        property int phase: 0
        property int ticks: 0
        property int completedCycles: 0

        QtObject {
            id: gitService
            property string repoRoot: "/synthetic/repository"
            property bool repoIsLocal: true
        }
        QtObject {
            id: branchWorkspaceService
            property string repositoryPath: gitService.repoRoot
            property bool refreshing: false
            property bool actionBusy: false
            property var worktrees: []
        }
        QtObject {
            id: repositoryService
            property string repositoryPath: gitService.repoRoot
            property bool refreshing: false
            property bool actionBusy: false
            property string actionName: ""
            property string actionStatus: "READY"
            property string lastError: ""
            property var remotes: []
            property var remoteBranches: {
                const rows=[];
                for (let i=0;i<4000;i++)
                    rows.push({name:"origin/branch-"+i,remote:"origin",shortSha:"1234567890",epoch:0});
                return rows;
            }
            property var tags: []
            property var configRows: []
            property var submodules: []
            property var hooks: []
            property var ignoreLines: []
            property var attributeLines: []
            property string tagRemoteCheckState: "UNCHECKED"
            property string tagRemoteCheckRemote: ""
            property string tagRemoteCheckTag: ""
            property string tagRemoteTarget: ""
            property string tagRemoteLocalTarget: ""
            property string healthOutput: ""
            property string healthRecommendation: ""
            property string healthSummary: ""
            property string healthState: "UNVERIFIED"
            property int looseObjectCount: 0
            property int packedObjectCount: 0
            property int packCount: 0
            property int prunePackableCount: 0
            property int garbageObjectCount: 0
            property int fsckDanglingCount: 0
            property int fsckUnreachableCount: 0
            property int fsckWarningCount: 0
            property int fsckErrorCount: 0
            property string looseObjectSize: "0 bytes"
            property string packedObjectSize: "0 bytes"
            property string garbageObjectSize: "0 bytes"
            signal refreshed()
            signal actionFinished(string action, bool success, string detail)
            function clearTagRemoteCheck() { tagRemoteCheckState="UNCHECKED"; }
        }
        Item { id: gitModeButtonRow; anchors.bottom: parent.bottom; height: 50 }
        // EXACT_PRODUCTION_LOADER
        function require(ok, message) {
            if (!ok) {
                console.error("GIT_REPOSITORY_RETIREMENT_FAIL // "+message);
                Qt.exit(1);
            }
            return ok;
        }
        function findEditor(item, placeholder) {
            if (item.placeholder === placeholder && typeof item.text === "string")
                return item;
            for (const child of item.children || []) {
                const found=findEditor(child,placeholder);
                if (found) return found;
            }
            return null;
        }
        Timer {
            interval: 100; running: true; repeat: true
            onTriggered: {
                if (++root.ticks>160) { root.require(false,"timeout phase "+root.phase); return; }
                const loader=gitRepositoryViewLoader;
                const view=loader.item;
                if (root.phase===0) {
                    if (!root.require(!view,"initially dormant")) return;
                    root.menuOpen=true;
                    if (!root.require(loader.active && loader.asynchronous,"progressive demand")) return;
                    root.menuOpen=false;
                    root.menuOpen=true;
                    const immediate=loader.ensureLoaded();
                    if (!root.require(immediate && immediate===loader.item && !loader.asynchronous,"synchronous fallback")) return;
                    root.phase=1;
                } else if (root.phase===1) {
                    if (!view) return;
                    if (!root.require(view.repositoryService===repositoryService
                            && view.gitService===gitService && view.branchWorkspaceService===branchWorkspaceService,
                            "outer service identities")) return;
                    view.selectedRemoteBranch="origin/branch-3999";
                    view.subMode="config";
                    const editor=root.findEditor(view,"FILTER CONFIG // KEY OR VALUE");
                    if (!root.require(!!editor,"configuration filter editor")) return;
                    editor.text="fetch";
                    root.menuOpen=false;
                    root.phase=2;
                } else if (root.phase===2) {
                    if (view) return;
                    if (!root.require(loader.retainedState && loader.retainedState.configFilter==="fetch"
                            && repositoryService.remoteBranches.length===4000,
                            "state survives, service inventory remains")) return;
                    root.completedCycles++;
                    root.menuOpen=true;
                    root.phase=3;
                } else if (root.phase===3) {
                    if (!view) return;
                    if (!root.require(view.subMode==="config" && view.selectedRemoteBranch==="origin/branch-3999"
                            && view.configFilterText==="fetch","restored browsing state")) return;
                    const editor=root.findEditor(view,"REMOTE NAME");
                    if (!root.require(!!editor,"remote draft editor")) return;
                    editor.text="unfinished-remote";
                    root.menuOpen=false;
                    root.phase=4;
                } else if (root.phase===4) {
                    if (!root.require(view && root.findEditor(view,"REMOTE NAME").text==="unfinished-remote",
                            "draft prevents retirement")) return;
                    root.menuOpen=true;
                    root.findEditor(view,"REMOTE NAME").text="";
                    repositoryService.actionBusy=true;
                    root.menuOpen=false;
                    root.phase=5;
                } else if (root.phase===5) {
                    if (!root.require(!!view,"busy service prevents retirement")) return;
                    repositoryService.actionBusy=false;
                    root.phase=6;
                } else if (root.phase===6) {
                    if (view) return;
                    root.completedCycles++;
                    gitService.repoRoot="/synthetic/other";
                    root.menuOpen=true;
                    root.phase=7;
                } else if (root.phase===7) {
                    if (!view) return;
                    if (!root.require(view.subMode==="remotes" && view.configFilterText===""
                            && view.selectedRemoteBranch==="","different repository refuses old state")) return;
                    root.menuOpen=false;
                    root.menuOpen=true;
                    if (!root.require(loader.item===view,"rapid reopen preserves instance")) return;
                    root.phase=8;
                } else if (root.phase===8) {
                    if (!root.require(!!view,"reopen cancels retirement")) return;
                    root.menuOpen=false;
                    root.phase=9;
                } else if (root.phase===9) {
                    if (view) return;
                    root.completedCycles++;
                    root.gitRepositoryProgressiveCandidate=false;
                    root.gitRepositoryRetirementCandidate=false;
                    root.menuOpen=true;
                    root.phase=10;
                } else if (root.phase===10) {
                    if (!view) return;
                    root.menuOpen=false;
                    root.phase=11;
                } else {
                    if (!root.require(!!view && !loader.asynchronous && root.visible && root.completedCycles===3,
                            "legacy default retains page and chassis")) return;
                    console.log("GIT_REPOSITORY_RETIREMENT_PASS // cycles="+root.completedCycles);
                    Qt.exit(0);
                }
            }
        }
    }
}
