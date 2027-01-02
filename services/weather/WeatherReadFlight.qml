import QtQuick

// One existing provider process, one exact stdout + exit receipt.
// No provider selection, timeout simulation, polling or I/O here.
QtObject {
    id: flight
    property string phase: "idle"
    readonly property bool busy: phase === "running"
    readonly property var lifecycle: ({phase:phase,progress:-1})
    property string response: ""
    property int code: -1
    property bool streamed: false
    property bool exited: false
    signal received(string raw, int exitCode)
    function begin() {
        if (busy) return false;
        response=""; code=-1; streamed=false; exited=false;
        phase="running"; return true;
    }
    function receive(raw) {
        if (!busy || streamed) return;
        response=String(raw || ""); streamed=true; maybeSettle();
    }
    function exit(exitCode) {
        if (!busy || exited) return;
        code=exitCode; exited=true; maybeSettle();
    }
    function maybeSettle() {
        if (busy && streamed && exited) received(response,code);
    }
    function finish(outcome) {
        if (!busy || !streamed || !exited || !["success","failure","cancelled"].includes(outcome)) return;
        phase=outcome;
        response="";
    }
}
