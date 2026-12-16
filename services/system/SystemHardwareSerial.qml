import QtQuick
import Quickshell
import Quickshell.Io

// Only instantiated after explicit Reveal. Never writes to telemetry or reports.
Item {
    id: root
    required property string subjectKey
    required property string fingerprint
    property string requestKey: ""
    property string requestFingerprint: ""
    property string result: "Reading locally…"
    property string localOutput: ""
    property bool exited: false
    property bool stdoutDone: false
    property bool succeeded: false
    function finish() {
        if (!exited || !stdoutDone) return;
        deadline.stop();
        if (requestKey !== subjectKey || requestFingerprint !== fingerprint) {
            localOutput = "";
            result = "Device changed";
            return;
        }
        let answer = {};
        if (succeeded) {
            try { answer = JSON.parse(localOutput); } catch (error) {}
        }
        localOutput = "";
        result = answer && answer.status === "reported" && typeof answer.value === "string"
            ? answer.value.slice(0,160)
            : answer && answer.status === "changed" ? "Device changed" : "Not reported";
    }

    Component.onCompleted: {
        requestKey = subjectKey;
        requestFingerprint = fingerprint;
        if (!requestKey || !/^[a-f0-9]{64}$/.test(requestFingerprint)) {
            result = "Not reported";
            return;
        }
        serialReader.exec(["/usr/bin/python3", Quickshell.configDir
            + "/services/system/system_hardware_identity.py", "serial", requestKey, requestFingerprint]);
        deadline.restart();
    }
    Timer {
        id: deadline
        interval: 2500
        onTriggered: serialReader.running = false
    }
    Process {
        id: serialReader
        stdout: StdioCollector {
            onStreamFinished: { root.localOutput = text; root.stdoutDone = true; root.finish(); }
        }
        stderr: StdioCollector {}
        onExited: function(code,status) {
            root.exited = true;
            root.succeeded = code === 0 && status === 0;
            root.finish();
        }
    }
}