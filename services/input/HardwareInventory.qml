pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// One read-only discovery authority. Refresh only on explicit request or page entry.
Scope {
    id: inventory
    property var groups: []
    property var errors: []
    property string status: "idle"
    // Presentation receipt: an accepted packet alone is not completion.
    // Final loading state is set only when the read-only helper retires.
    property string discoveryLoadingPhase: "idle"
    property string selectedId: ""
    property bool returned: false
    // Include the admitted request before Process.running updates. This
    // closes the same-event duplicate-refresh window.
    readonly property bool busy: scan.running || discoveryLoadingPhase === "running"
    function select(id) {
        if (groups.some(g => g.id === id)) selectedId = id;
    }
    function matching(category) {
        return groups.filter(g => category === "all" || g.categories.includes(category));
    }
    function refresh() {
        if (busy) return;
        returned = false;
        status = "reading";
        discoveryLoadingPhase = "running";
        scan.exec(["python3", "-B", "-I", Quickshell.shellPath("services/input/HardwareInventory.py")]);
    }
    function accept(raw) {
        returned = true;
        try {
            const data = JSON.parse(raw);
            if (data.version !== 1 || !["ok", "partial"].includes(data.status)
                    || !Array.isArray(data.groups) || !Array.isArray(data.errors)
                    || !data.groups.every(g => g && typeof g.id === "string"
                        && typeof g.name === "string" && typeof g.transport === "string"
                        && Array.isArray(g.categories) && Array.isArray(g.endpoints)
                        && g.endpoints.every(e => e && typeof e.name === "string"
                            && typeof e.event === "string" && Array.isArray(e.capabilities))))
                throw new Error("Invalid inventory");
            groups = data.groups;
            errors = data.errors;
            if (!groups.some(g => g.id === selectedId)) selectedId = "";
            status = data.status;
        } catch (_) {
            status = "unavailable";
        }
    }
    Process {
        id: scan
        running: false
        stdout: StdioCollector {
            onStreamFinished: inventory.accept(this.text)
        }
        onExited: function(code, exitStatus) {
            if (code !== 0 || exitStatus !== 0 || !inventory.returned)
                inventory.status = "unavailable";
            inventory.discoveryLoadingPhase = inventory.status === "ok" && code === 0
                && exitStatus === 0 && inventory.returned ? "success" : "failure";
        }
    }
}
