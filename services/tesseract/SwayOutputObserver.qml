import QtQuick
import Quickshell
import Quickshell.Io

// One shell-owned read-only observer. No polling, no launch on startup,
// no command execution interface. A result is a sample, not a live receipt.
Scope {
    id: observer
    property string status: "idle"
    property string reason: ""
    property var outputs: []
    property double sampledAt: 0
    property bool exitSeen: false
    property bool streamSeen: false
    property int exitCode: -1
    property string received: ""
    readonly property bool busy: status === "reading"

    function refresh() {
        if (busy || reader.running) return false;
        outputs = [];
        sampledAt = 0;
        reason = "";
        received = "";
        exitSeen = false;
        streamSeen = false;
        exitCode = -1;
        status = "reading";
        reader.running = true;
        return true;
    }

    function finish() {
        if (!busy || !exitSeen || !streamSeen) return;
        const raw = received;
        received = "";
        if (exitCode === 0) {
            try {
                const result = JSON.parse(raw);
                if (result.version !== 1) throw Error("version");
                if (result.status === "sampled" && Array.isArray(result.outputs)) {
                    outputs = result.outputs;
                    sampledAt = Date.now();
                    status = "sampled";
                    return;
                }
                if (result.status === "unavailable") reason = String(result.reason);
                else reason = "INVALID_RESPONSE";
            } catch (error) { reason = "INVALID_RESPONSE"; }
        } else reason = "READER_FAILED";
        status = "unavailable";
    }

    // Only an exact output match is returned. No namespace-as-identity lookup.
    function outputFor(name) {
        if (status !== "sampled") return null;
        const matches = outputs.filter(output => output.name === name);
        return matches.length === 1 ? matches[0] : null;
    }

    // A one-shot deadline also covers failure to start the helper.
    Timer {
        interval: 4000
        running: observer.busy
        repeat: false
        onTriggered: {
            observer.reason = "READER_TIMEOUT";
            observer.status = "unavailable";
            reader.running = false;
        }
    }
    Process {
        id: reader
        running: false
        command: ["python3", "-B", "-I",
            Quickshell.shellPath("services/tesseract/SwayOutputObservation.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!observer.busy) return;
                observer.received = this.text;
                observer.streamSeen = true;
                observer.finish();
            }
        }
        onExited: function(code, exitStatus) {
            if (!observer.busy) return;
            observer.exitCode = exitStatus === 0 ? code : -1;
            observer.exitSeen = true;
            observer.finish();
        }
    }
}
