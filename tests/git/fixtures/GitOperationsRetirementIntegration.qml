import QtQuick
import QtQuick.Window
import Quickshell
import "widgets"
import "services/git"

ShellRoot {
    Window {
        id: root
        width: 1100; height: 720; visible: true
        property bool menuOpen: false
        readonly property bool openContentReady: menuOpen
        property bool gitOperationsRetirementCandidate: true
        property bool gitOperationsProgressiveCandidate: true
        property bool gitCanGoBack: false
        property string activePage: "git"
        property string gitView: "operations"
        property int phase: 0
        property int ticks: 0

        GitOperationJournalService {
            id: operationJournalService
            deferInitialLoad: true
            repositoryPath: "fixture"
            function reviewUndoSelectionAt(index, id) {
                const row = reviewRecordAt(index, id);
                return row ? {record: row, selection: null} : null;
            }
            entries: [{id:"fixture-0",repository:"fixture",kind:"SYNTHETIC",status:"COMPLETE"}]
        }
        QtObject {
            id: operationRecoveryService
            property bool busy: false
            signal recoveryStarted(string operationId)
            signal recoveryFinished(string operationId, bool success, string detail)
            function preview(record) { return {allowed:false,strategy:"REFUSE",reason:"FIXTURE"}; }
            function executeSelected(selection) { root.require(false,"unexpected dispatch"); }
        }
        Item { id: gitModeButtonRow; anchors.bottom: parent.bottom; height: 50 }
        // EXACT_PRODUCTION_LOADER
        function require(ok, message) {
            if (!ok) { console.error("GIT_RETIREMENT_INTEGRATION_FAIL // "+message); Qt.exit(1); }
            return ok;
        }

        Timer {
            interval: 100; running: true; repeat: true
            onTriggered: {
                if (++root.ticks>100) { root.require(false,"timeout phase "+root.phase); return; }
                const loader=gitOperationsViewLoader;
                if (root.phase===0) {
                    if (!root.require(!loader.item,"initially dormant")) return;
                    root.menuOpen=true;
                    if (!root.require(loader.active && loader.asynchronous,"progressive demand")) return;
                    root.menuOpen=false;
                    root.menuOpen=true;
                    const immediate=loader.ensureLoaded();
                    if (!root.require(immediate && immediate===loader.item && !loader.asynchronous,"synchronous fallback")) return;
                    root.phase=1;
                } else if (root.phase===1) {
                    if (!loader.item || loader.item.entries.length!==1) return;
                    operationRecoveryService.busy=true;
                    operationRecoveryService.recoveryStarted("fixture-0");
                    root.menuOpen=false;
                    root.phase=2;
                } else if (root.phase===2) {
                    if (!root.require(loader.item && loader.item.entries.length===0
                            && loader.item.statusText==="UNDO // RUNNING","busy view retained, model quiesced")) return;
                    operationRecoveryService.busy=false;
                    operationRecoveryService.recoveryFinished("fixture-0",true,"fixture finished");
                    root.phase=3;
                } else if (root.phase===3) {
                    if (loader.item) return;
                    if (!root.require(loader.retainedStatus==="UNDO // COMPLETE // fixture finished","completed status preserved")) return;
                    operationRecoveryService.recoveryStarted("fixture-1");
                    operationRecoveryService.recoveryFinished("fixture-1",false,"offline refusal");
                    operationJournalService.entries=[{id:"fixture-1",repository:"fixture",kind:"SYNTHETIC",status:"COMPLETE"}];
                    root.menuOpen=true;
                    root.phase=4;
                } else if (root.phase===4) {
                    if (!loader.item || loader.item.entries.length!==1) return;
                    if (!root.require(loader.item.statusText==="UNDO // REFUSED // offline refusal"
                            && loader.item.selectedRecord.id==="fixture-1","fresh data and absent-page status")) return;
                    const before=loader.item;
                    root.menuOpen=false;
                    root.menuOpen=true;
                    if (!root.require(loader.item===before,"rapid reopen retains instance")) return;
                    root.phase=5;
                } else if (root.phase===5) {
                    if (!root.require(loader.item && root.visible,"deferred retirement cancelled")) return;
                    root.menuOpen=false;
                    root.phase=6;
                } else if (root.phase===6) {
                    if (loader.item) return;
                    if (!root.require(root.visible,"chassis remains mapped")) return;
                    root.gitOperationsProgressiveCandidate=false;
                    root.gitOperationsRetirementCandidate=false;
                    root.menuOpen=true;
                    root.phase=7;
                } else if (root.phase===7) {
                    if (!loader.item) return;
                    root.menuOpen=false;
                    root.phase=8;
                } else {
                    if (!root.require(!!loader.item && !loader.asynchronous,"default policy retains synchronous page")) return;
                    console.warn("GIT_RETIREMENT_INTEGRATION_PASS");
                    Qt.exit(0);
                }
            }
        }
    }
}
