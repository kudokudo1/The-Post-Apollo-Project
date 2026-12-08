import QtQuick
import Quickshell
import Quickshell.Io
import "BaselineObservationReceiver.js" as Receiver

// Disposable native owner; deliberately not instantiated by shell.qml.
// One session per instance. No reload/restart loop or production cadence.
Scope {
    id: root
    readonly property bool pilotAllowed:
        Quickshell.env("POST_APOLLO_BASELINE_PILOT") === "DISPOSABLE_ONLY"
    property var owner: null
    property bool attempted: false
    property bool active: false
    property bool stopRequested: false
    property bool stderrSeen: false
    property int sessionTicket: 0
    property string state: "idle"
    signal completed(string outcome)

    function start(intervalMs, count, maxGapMs, capacity) {
        if (!pilotAllowed || attempted || active || worker.running
                || !Number.isInteger(intervalMs) || intervalMs < 100 || intervalMs > 10000
                || !Number.isInteger(count) || count < 1 || count > 600
                || intervalMs * count > 120000
                || !Number.isFinite(maxGapMs) || maxGapMs < intervalMs || maxGapMs > 60000
                || !Number.isInteger(capacity) || capacity < 1 || capacity > 4096)
            return false;
        owner = Receiver.create(capacity,maxGapMs);
        sessionTicket = Receiver.begin(owner,count);
        attempted = true;
        active = true;
        state = "running";
        deadline.interval = intervalMs * count + 5000;
        deadline.start();
        worker.exec(["/usr/bin/python3","-B",
            Quickshell.shellPath("services/system/baseline_worker.py"),
            "--interval-ms",String(intervalMs),"--count",String(count),
            "--max-gap-ms",String(maxGapMs)]);
        return true;
    }

    function requestStop(reason) {
        if (!active || stopRequested) return false;
        stopRequested = true;
        Receiver.revoke(owner,sessionTicket,reason === "operator" ? "operator" : "protocol");
        state = reason;
        deadline.stop();
        grace.start();
        if (worker.running) worker.write("!");
        return true;
    }

    function receive(chunk) {
        if (!active || stopRequested) return;
        if (!Receiver.receive(owner,sessionTicket,chunk)) requestStop("protocol");
    }

    function finish(code,status) {
        if (!active) return;
        // Upstream v0.2.1 Process::onFinished ends both parser streams
        // before exited. Actual deployed version still needs native qualification.
        deadline.stop();
        grace.stop();
        if (stderrSeen && !stopRequested)
            Receiver.revoke(owner,sessionTicket,"protocol");
        Receiver.drained(owner,sessionTicket);
        Receiver.exited(owner,sessionTicket,code === 0 && status === 0 ? 0 : 1);
        active = false;
        state = stopRequested ? state : owner.phase === "complete" ? "complete" : owner.reason;
        completed(state);
    }

    function history() { return owner ? Receiver.snapshot(owner) : []; }

    Process {
        id: worker
        stdinEnabled: true
        environment: ({ POST_APOLLO_BASELINE_PILOT: "DISPOSABLE_ONLY" })
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => root.receive(data)
        }
        stderr: SplitParser {
            splitMarker: ""
            onRead: data => {
                if (data.length > 0) {
                    root.stderrSeen = true;
                    root.requestStop("stderr");
                }
            }
        }
        onExited: function(code,status) { root.finish(code,status); }
    }

    Timer {
        id: deadline
        repeat: false
        onTriggered: root.requestStop("deadline")
    }

    Timer {
        id: grace
        interval: 1000
        repeat: false
        onTriggered: {
            if (!root.active) return;
            // Signal only the owned Process; never use an externally supplied PID.
            root.state = "termination unconfirmed";
            if (worker.running) worker.signal(9);
            // No exit callback means no completion or reuse. Fail closed.
        }
    }
}
