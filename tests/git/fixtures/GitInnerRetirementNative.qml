import QtQuick
import QtQuick.Window
import Quickshell
import "widgets"
import "services/git"

ShellRoot {
    id: harness
    property bool pageRequested: false
    property int phase: 0
    property int ticks: 0
    property int cycles: 0
    property int created: 0
    property int destroyed: 0
    property int dispatches: 0

    function inventory(generation) {
        const rows = [];
        for (let i = 0; i < 500; ++i)
            rows.push({id:"fixture-"+generation+"-"+i, kind:"SYNTHETIC", repository:"fixture",
                status:"COMPLETE", before:{head:"abcdef**********", refs:[{ref:"secret detail"}]},
                after:{head:"123456"}, undoState:"NOT_IMPLEMENTED"});
        return rows;
    }
    GitOperationJournalService {
        id: journal
        deferInitialLoad: true
        repositoryPath: "fixture"
        function reviewUndoSelectionAt(index, id) {
            const row = reviewRecordAt(index, id);
            return row ? {record: row, selection: null} : null;
        }
    }
    Component.onCompleted: {
        journal.entries = inventory(0);
        const row = journal.reviewRows()[0];
        const selected = journal.reviewRecordAt(row.sourceIndex, row.id);
        if (!require(journal.reviewRows().length === 500 && !journal.loadRequested
                && row.beforeHead === "abcdef******" && row.afterHead === "123456"
                && row.before === undefined && row.after === undefined && row.metadata === undefined
                && selected.before.refs[0].ref === "secret detail"
                && journal.reviewRecordAt(row.sourceIndex, "other") === null
                && journal.reviewRecordAt(-1, row.id) === null,
                "bounded summaries, no eager load, and separate exact selected evidence")) return;
        const duplicate = {id:row.id, kind:"SIBLING", repository:"fixture",
            before:{head:"duplicate"}};
        // Same-ID rows must not send Undo to a distinct position or repo.
        journal.entries = [{id:row.id, repository:"other", before:{head:"wrong"}}, duplicate,
            selected];
        const scoped = journal.reviewRows();
        if (!require(scoped.length === 2 && scoped[0].sourceIndex === 1
                && journal.reviewRecordAt(scoped[0].sourceIndex, row.id).kind === "SIBLING"
                && journal.reviewRecordAt(scoped[1].sourceIndex, row.id) === selected
                && journal.reviewRecordAt(0, row.id) === null,
                "scoped exact record even with same IDs")) return;
        journal.entries = inventory(0);
        journal.loadRequested = true;
        journal.storageReady = true;
        if (!require(journal.recordById("fixture-0-499") === journal.entries[499]
                && journal.recordById("does-not-exist") === null, "single record lookup")) return;
    }
    QtObject {
        id: recovery
        property bool busy: false
        signal recoveryStarted(string operationId)
        signal recoveryFinished(string operationId, bool success, string detail)
        function preview(record) {
            return {allowed:false,strategy:"REFUSE",
                reason: record.before.refs[0].ref === "secret detail" ? "DISPOSABLE FIXTURE" : "EVIDENCE NOT PROVIDED"};
        }
        function executeSelected(selection) {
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
                journal.entries=harness.inventory(harness.cycles);
                journal.operationStarted(journal.entries[0].id,journal.entries[0]);
                recovery.busy=true;
                harness.pageRequested=true;
                presentation.active=true;
                harness.phase=1;
            } else if (harness.phase===1) {
                const view=presentation.item;
                if (!view || view.entries.length!==500) return;
                if (!harness.require(view.selectedRecord.id===journal.entries[0].id
                        && view.selectedPreview.reason==="DISPOSABLE FIXTURE"
                        && view.entries[0].before === undefined && view.entries[0].after === undefined
                        && harness.created===harness.destroyed+1 && recovery.busy,
                        "fresh journal, one instance, retained service")) return;
                // Quiesce first, keep the native window mapped.
                harness.pageRequested=false;
                harness.phase=2;
            } else if (harness.phase===2) {
                if (!harness.require(presentation.item && presentation.item.entries.length===0
                        && !presentation.item.selectedRecord,
                        "hidden view drops summaries and selected detail")) return;
                presentation.active=false;
                harness.phase=3;
            } else {
                if (presentation.item || harness.created!==harness.destroyed) return;
                if (!harness.require(recovery.busy && journal.entries.length===500,
                        "service and journal survive child destruction")) return;
                recovery.busy=false;
                journal.operationFinished(journal.entries[0].id,true,journal.entries[0]);
                harness.cycles++;
                if (harness.cycles===30) {
                    console.warn("GIT_INNER_RETIREMENT_PASS // cycles="+harness.cycles
                        +" created="+harness.created+" destroyed="+harness.destroyed);
                    Qt.exit(0);
                } else {
                    harness.phase=0;
                }
            }
        }
    }
}
