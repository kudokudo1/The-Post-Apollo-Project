import QtQuick
import Quickshell
import Quickshell.Io

// Presentation cache, not a SystemTelemetry publisher. Holds no serials.
Scope {
    id: root
    property bool demanded: false
    property var systemRows: []
    readonly property string keySet: demanded ? JSON.stringify([...new Set(systemRows
        .map(row => String(row.id || ""))
        .filter(key => /^system:(cpu|gpu:CARD[0-9]+|disk:[a-zA-Z0-9_.:+-]{1,40}|net:[a-zA-Z0-9_.:+-]{1,40})$/.test(key)))].sort()) : ""
    property string capturedKeys: ""
    property string requestKeys: ""
    property var records: ({})
    property bool busy: false
    property bool stdoutDone: false
    property bool exited: false
    property bool succeeded: false
    property string output: ""

    function settle() {
        if (!demanded || !keySet || keySet === "[]") return;
        if (busy || capturedKeys === keySet) return;
        requestKeys = keySet;
        busy = true;
        stdoutDone = false;
        exited = false;
        succeeded = false;
        output = "";
        worker.exec(["/usr/bin/python3", Quickshell.configDir
            + "/services/system/system_hardware_identity.py", "catalog", keySet]);
        deadline.restart();
    }
    onKeySetChanged: {
        // IDs changing invalidates older inventory, including disconnected devices.
        capturedKeys = "";
        records = ({});
        Qt.callLater(settle);
    }

    function publish() {
        if (!busy || !stdoutDone || !exited) return;
        deadline.stop();
        if (demanded && keySet === requestKeys) {
            const next = Object.create(null);
            if (succeeded) {
                try {
                    const payload = JSON.parse(output);
                    for (const key of JSON.parse(requestKeys)) {
                        const row = payload && payload[key];
                        if (!row || typeof row !== "object") continue;
                        const record = {};
                        for (const field of ["handle","maker","model","chipset","boardMaker","board",
                                              "driver","firmware","source","fingerprint"])
                            record[field] = typeof row[field] === "string" ? row[field].slice(0,160) : "";
                        record.serialCapable = row.serialCapable === true
                            && /^[a-f0-9]{64}$/.test(record.fingerprint);
                        next[key] = record;
                    }
                } catch (error) {}
            }
            records = next;
            capturedKeys = requestKeys;
        }
        output = "";
        busy = false;
        Qt.callLater(settle);
    }

    function recordFor(key) {
        return records[key] || null;
    }
    function titleFor(entry, fallback) {
        const row = entry && entry._systemRecord ? recordFor(entry.id) : null;
        return row && row.model ? row.handle + " // " + row.model : fallback;
    }

    Timer {
        id: deadline
        interval: 3500
        onTriggered: { root.succeeded = false; worker.running = false; }
    }
    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: { root.output = text; root.stdoutDone = true; root.publish(); }
        }
        stderr: StdioCollector {}
        onExited: function(code, status) {
            root.exited = true;
            root.succeeded = code === 0 && status === 0;
            root.publish();
        }
    }
}