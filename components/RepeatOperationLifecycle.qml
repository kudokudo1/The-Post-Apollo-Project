import QtQuick

// Presentation receipt only. The owner calls begin after admitting its exact
// operation, and complete only from its existing validated terminal result.
// No request, I/O, timeout, retry, progress timer or authority lives here.
QtObject {
    id: life
    readonly property string phase: internalPhase
    readonly property real progress: measuredProgress
    readonly property bool busy: phase === "running"
    readonly property var ticket: activeTicket
    property string internalPhase: "idle"
    property real measuredProgress: -1
    property var activeTicket: null
    property int generation: 0

    function begin(scope) {
        if (busy) return null;
        const next=Object.freeze({generation:++generation,scope:scope});
        activeTicket=next;
        measuredProgress=-1;
        internalPhase="running";
        return next;
    }
    function advance(exact, value) {
        if (!busy || !exact || exact!==activeTicket || !Number.isFinite(value) || value<0 || value>1)
            return false;
        measuredProgress=value;
        return true;
    }
    function complete(exact, outcome) {
        if (!busy || !exact || exact!==activeTicket
                || !["success","failure","cancelled"].includes(outcome)) return false;
        internalPhase=outcome;
        activeTicket=null;
        return true;
    }
    function invalidate(exact) { return complete(exact,"cancelled"); }
    function reset() {
        if (busy) return false;
        activeTicket=null;
        measuredProgress=-1;
        internalPhase="idle";
        return true;
    }
}
