import QtQuick
import Quickshell
import Quickshell.Io
import "NotesRecordBridgeLifecycle.js" as Lifecycle

// Explicit disposable fixture only; NOT imported by live Notes.
Scope {
    id: bridge
    property var flight: Lifecycle.idle()
    readonly property bool busy: flight.active
    readonly property bool writeLocked: flight.locked
    readonly property bool liveWriteReady: false
    property string status: "IDLE"
    property string errorCode: ""
    property var result: null
    signal completed()
    function request(path,operation,args) {
        if (busy || worker.running) return false;
        const started=Lifecycle.begin(flight,operation,args,path);
        if (!started) return false;
        flight=started;
        result=null;
        errorCode="";
        status="RUNNING";
        deadline.restart();
        worker.exec({command:["/usr/bin/python3","-I","-B",
            Quickshell.shellPath("scripts/notes/record_bridge_fixture.py")]});
        return true;
    }
    function cancel() {
        if (!busy) return;
        flight=Lifecycle.signal(flight,flight.token,"cancel",null);
        status=flight.write?"WRITE OUTCOME UNKNOWN // DRAINING":"CANCEL REQUESTED";
        if (worker.running) worker.running=false;
        acceptResult();
    }
    function acceptResult() {
        if (!busy) return;
        const outcome=Lifecycle.outcome(flight);
        if (!outcome) return;
        deadline.stop();
        flight=Lifecycle.settle(flight,outcome);
        result=outcome.result;
        errorCode=outcome.error;
        status=outcome.status;
        completed();
    }
    Timer {
        id: deadline
        interval: 20000
        repeat: false
        onTriggered: bridge.cancel()
    }
    Process {
        id: worker
        stdinEnabled: true
        onStarted: {
            if (!bridge.flight.active || bridge.flight.cancelled) { worker.running=false; return; }
            worker.write(bridge.flight.frame);
            bridge.flight=Lifecycle.signal(bridge.flight,bridge.flight.token,"sent",null);
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!bridge.flight.active) return;
                bridge.flight=Lifecycle.signal(bridge.flight,bridge.flight.token,"stream",String(text||""));
                bridge.acceptResult();
            }
        }
        stderr: StdioCollector {}
        onExited: function(code,exitStatus) {
            if (!bridge.flight.active) return;
            bridge.flight=Lifecycle.signal(bridge.flight,bridge.flight.token,"exit",Number(code));
            bridge.acceptResult();
        }
    }
}
