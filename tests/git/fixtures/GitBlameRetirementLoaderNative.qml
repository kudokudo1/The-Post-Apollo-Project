import QtQuick
import QtQuick.Window
import Quickshell
ShellRoot {
    Window {
        id: root
        width: 900; height: 650; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool blameOpen: false
        property bool gitBlameRetirementCandidate: true
        property bool gitCanGoBack: false
        property var activeTextEditor: null
        property string activePage: "git"
        property string gitView: "history"
        property int phase: 0
        property int ticks: 0
        QtObject {
            id: blameService
            property string repositoryPath: "/fixture/repo"
            property bool busy: false
            property string filePath: "src/file"
            property string revision: "HEAD"
            property int requestedStartLine: 1
            property int requestedEndLine: 4
            property var groups: [{sha:"abc",sourcePath:"src/file",startLine:1,endLine:4,originalStartLine:1}]
            property var rows: []
        }
        component GitBlameView: Item {
            id: root
            property var blameService
            property string pathText: ""
            property string revisionText: "WORKTREE"
            property string startLineText: ""
            property string endLineText: ""
            property bool groupedMode: true
            property int selectedIndex: -1
            signal closeRequested()
            function selectedRecord() {
                const rows=groupedMode ? blameService.groups : blameService.rows;
                return rows[selectedIndex] || null;
            }
            QtObject {
                id: provenanceList
                property bool moving: false
                property real contentY: 0
                property real originY: 0
            }
            // EXACT_STATE_FUNCTIONS
        }
        Item { id: gitModeButtonRow; height: 50; anchors.bottom: parent.bottom }
        // EXACT_LOADER
        function closeBlame() { blameOpen=false; }
        function require(ok,message) {
            if (!ok) { console.error("BLAME_RETIREMENT_FAIL // "+message); Qt.exit(1); }
            return ok;
        }
        Timer {
            interval: 100; repeat: true; running: true
            onTriggered: {
                if (++root.ticks>120) { root.require(false,"timeout "+root.phase); return; }
                const loader=gitBlameViewLoader;
                const view=loader.item;
                if (root.phase===0) {
                    if (!root.require(!view,"dormant")) return;
                    root.menuOpen=true; root.blameOpen=true; root.phase=1;
                } else if (root.phase===1) {
                    if (!view) return;
                    if (!root.require(view.blameService===blameService,"service identity")) return;
                    view.pathText="draft/path"; view.revisionText="HEAD";
                    view.startLineText="2"; view.endLineText="5"; view.selectedIndex=0;
                    blameService.busy=true; root.menuOpen=false; root.phase=2;
                } else if (root.phase===2) {
                    if (!root.require(view && !view.visible,"busy retained")) return;
                    blameService.busy=false; root.phase=3;
                } else if (root.phase===3) {
                    if (view) return;
                    if (!root.require(loader.retainedState.pathText==="draft/path","draft snapshot")) return;
                    blameService.groups=[{sha:"other",sourcePath:"other",startLine:8,endLine:9,originalStartLine:8},blameService.groups[0]];
                    root.menuOpen=true; root.phase=4;
                } else if (root.phase===4) {
                    if (!view) return;
                    if (!root.require(view.pathText==="draft/path" && view.startLineText==="2"
                        && view.endLineText==="5" && view.selectedIndex===1,"draft and row identity")) return;
                    root.blameOpen=false; root.blameOpen=true; root.phase=5;
                } else if (root.phase===5) {
                    if (!root.require(!!view,"rapid reopen")) return;
                    root.blameOpen=false; root.phase=6;
                } else if (root.phase===6) {
                    if (view) return;
                    blameService.repositoryPath="/fixture/other"; root.blameOpen=true; root.phase=7;
                } else if (root.phase===7) {
                    if (!view) return;
                    if (!root.require(view.pathText==="" && view.selectedIndex===-1,"wrong repo refused")) return;
                    root.gitBlameRetirementCandidate=false; root.menuOpen=false; root.phase=8;
                } else {
                    if (!root.require(!!view,"legacy retention")) return;
                    console.log("BLAME_RETIREMENT_PASS"); Qt.exit(0);
                }
            }
        }
    }
}
