import QtQuick
import QtQuick.Window
import Quickshell
import "widgets"

ShellRoot {
    id: harness
    property bool pageRequested: false
    property int phase: 0
    property int ticks: 0
    property int cycles: 0
    property int created: 0
    property int destroyed: 0
    property int dispatches: 0

    QtObject {
        id: journal
        property var repositoryEntries: inventory(0)
        signal operationStarted(string operationId, var record)
        signal operationFinished(string operationId, bool success, var record)
        function inventory(generation) {
            const rows = [];
            for (let i=0; i<500; ++i)
                rows.push({id:"fixture-"+generation+"-"+i,kind:"SYNTHETIC",
                    status:"COMPLETE", before:{head:"abcdef"}, after:{head:"123456"},
                    undoState:"NOT_IMPLEMENTED"});
            return rows;
        }
    }
    QtObject {
        id: recovery
        property bool busy: false
        signal recoveryStarted(string operationId)
        signal recoveryFinished(string operationId, bool success, string detail)
        function preview(record) {
            return {allowed:false,strategy:"REFUSE",reason:"DISPOSABLE FIXTURE"};
        }
        function execute(operationId, record) {
            harness.dispatches++;
            harness.require(false,"unexpected recovery dispatch");
        }
    }

    // The native window stays alive and visible; only the child UI is retired.
    Window {
        id: chassis
        width: 1100; height: 720; visible: true
        Loader {
            id: presentation
            anchors.fill: parent
            active: false
            asynchronous: false
            visible: harness.pageRequested
            sourceComponent: GitOperationsView {
                operationJournal: journal
                recoveryService: recovery
                Component.onCompleted: harness.created++
                Component.onDestruction: harness.destroyed++
            }
        }
    }

    function require(ok, message) {
        if (!ok) {
            console.error("GIT_INNER_RETIREMENT_FAIL // "+message);
            Qt.exit(1);
        }
        return ok;
    }

    Timer {
        interval: 50; repeat: true; running: true
        onTriggered: {
            if (++harness.ticks > 300) {
                harness.require(false,"timeout at phase "+harness.phase);
                return;
            }
            if (!harness.require(chassis.visible && harness.dispatches===0,
                    "chassis and action boundaries")) return;
            if (harness.phase===0) {
                if (!harness.require(!presentation.item &&
                        harness.created===harness.destroyed,"dormant page")) return;
                journal.repositoryEntries=journal.inventory(harness.cycles);
                journal.operationStarted(journal.repositoryEntries[0].id,journal.repositoryEntries[0]);
                recovery.busy=true;
                harness.pageRequested=true;
                presentation.active=true;
                harness.phase=1;
            } else if (harness.phase===1) {
                const view=presentation.item;
                if (!view || view.entries.length!==500) return;
                if (!harness.require(view.selectedRecord.id===journal.repositoryEntries[0].id
                        && harness.created===harness.destroyed+1 && recovery.busy,
                        "fresh journal, one instance, retained service")) return;
                // Quiesce first, keep the native window mapped.
                harness.pageRequested=false;
                harness.phase=2;
            } else if (harness.phase===2) {
                if (!harness.require(presentation.item && presentation.item.entries.length===0,
                        "hidden view drops presentation model")) return;
                presentation.active=false;
                harness.phase=3;
            } else {
                if (presentation.item || harness.created!==harness.destroyed) return;
                if (!harness.require(recovery.busy && journal.repositoryEntries.length===500,
                        "service and journal survive child destruction")) return;
                recovery.busy=false;
                journal.operationFinished(journal.repositoryEntries[0].id,true,journal.repositoryEntries[0]);
                harness.cycles++;
                if (harness.cycles===30) {
                    console.log("GIT_INNER_RETIREMENT_PASS // cycles="+harness.cycles
                        +" created="+harness.created+" destroyed="+harness.destroyed);
                    Qt.exit(0);
                } else {
                    harness.phase=0;
                }
            }
        }
    }
}
