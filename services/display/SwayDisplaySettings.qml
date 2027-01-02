import QtQuick
import Quickshell
import Quickshell.Io

// Do not enable until the native output-management guardian is qualified.
Scope {
    id: owner
    property var outputs: []
    property string statusText: "Refresh to read Sway displays"
    property bool busy: false
    property string readPhase: "idle"
    property bool readRetiring: false
    readonly property bool previewAvailable: false
    readonly property bool previewActive: false
    readonly property int previewRemainingSeconds: 0
    readonly property string previewOutputName: ""
    readonly property string previewUnavailableReason: "Preview unavailable: the compositor preview and rollback path is not verified"
    property bool exitSeen: false
    property bool streamSeen: false
    property int exitCode: -1
    property string response: ""

    function refresh() {
        if (busy || readRetiring || reader.running) return false;
        busy = true;
        readPhase = "running";
        statusText = "Reading Sway displays…";
        outputs = [];
        exitSeen = false;
        streamSeen = false;
        response = "";
        reader.running = true;
        return true;
    }

    function previewMode(outputName, mode) {
        statusText = previewUnavailableReason;
        return false;
    }
    function preview(outputName, mode, x, y, scale) {
        // Refuse legacy compound drafts rather than silently dropping fields.
        statusText = previewUnavailableReason;
        return false;
    }
    function keep() { return false; }
    function revert() { return false; }

    function finish() {
        if (!busy || !exitSeen || !streamSeen) return;
        busy = false;
        try {
            const sample = JSON.parse(response);
            if (exitCode !== 0 || sample.version !== 1 || sample.status !== "sampled"
                    || !Array.isArray(sample.outputs))
                throw Error("invalid sample");
            outputs = sample.outputs;
            statusText = outputs.length > 0 ? "Sway displays updated" : "No active Sway displays";
            readPhase = "success";
        } catch (_) {
            outputs = [];
            statusText = "Sway display inventory unavailable";
            readPhase = "failure";
        } finally {
            response = "";
        }
    }

    Timer {
        interval: 4000
        running: owner.busy
        onTriggered: {
            owner.readRetiring=true;
            owner.busy = false;
            owner.response = "";
            owner.statusText = "Sway display inventory timed out";
            owner.readPhase = "failure";
            reader.running = false;
        }
    }

    Process {
        id: reader
        running: false
        command: ["python3", "-B", "-I",
            Quickshell.shellPath("services/display/SwayDisplayInventory.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                if(owner.readRetiring){owner.streamSeen=true;if(owner.exitSeen)owner.readRetiring=false;return;}
                if (!owner.busy) return;
                owner.response = this.text;
                owner.streamSeen = true;
                owner.finish();
            }
        }
        onExited: function(code, status) {
            if(owner.readRetiring){owner.exitSeen=true;if(owner.streamSeen)owner.readRetiring=false;return;}
            if (!owner.busy) return;
            owner.exitCode = status === 0 ? code : -1;
            owner.exitSeen = true;
            owner.finish();
        }
    }
}
