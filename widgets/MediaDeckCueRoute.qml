import QtQuick
import Quickshell
import Quickshell.Io

// Selecting an output only arms the painted Monitor In socket. A fresh
// accepted physical drop is the sole path that starts the CUE lease.
Item {
    id: route
    objectName: "mediaDeckCueRoute"
    visible: false
    property bool inventoryOpen: false
    property bool pairSeated: false
    property string selected: ""
    property var choices: []
    property string phase: "off"
    readonly property string sourcePort: "px6:cue-out"
    readonly property string monitorPort: "px6:cue-monitor-in"
    readonly property var available: choices.find(output => output.serial === selected) ?? null
    readonly property string status: phase === "live" ? "CONNECTED"
        : phase === "starting" ? "CONNECTING"
        : phase === "lost" ? "RESEAT TO CONNECT"
        : selected && !available ? "OUTPUT UNAVAILABLE"
        : available ? "PATCH MONITOR IN" : "SELECT OUTPUT"

    function inventory() {
        if (listing.running) return;
        listing.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/px6_cue_client.py"), "--list"]);
    }
    function pick(index) {
        const output = choices[index];
        if (!output || selected === output.serial) return;
        stop();
        selected = output.serial;
    }
    function stop() {
        phase = "off";
        if (lease.running) lease.running = false;
    }
    function acceptedDrop(head, socket, cord, settings) {
        // This function is driven only by the shared cord release, never by
        // restored layouts, geometry changes, picker selection, or reopen.
        const atSource = head === cord.firstId && socket === sourcePort;
        const atMonitor = head === cord.secondId && socket === monitorPort;
        if ((!atSource && !atMonitor) || !pairSeated || !available || lease.running
                || (settings.cueKind === "tracks" && !settings.cueTracks.length)) return;
        phase = "starting";
        const request = {socket: sourcePort, monitor: monitorPort, outputSerial: selected,
            source: settings.cueKind, tracks: settings.cueKind === "tracks" ? settings.cueTracks : [],
            level: settings.cueLevel / 100};
        lease.exec(["/usr/bin/python3", "-B", Quickshell.shellPath("scripts/audio/px6_cue_client.py"),
                    "--lease", JSON.stringify(request)]);
    }
    onPairSeatedChanged: if (!pairSeated) stop()
    onInventoryOpenChanged: if (inventoryOpen) inventory()
    Timer {
        interval: 2000
        repeat: true
        running: route.inventoryOpen || lease.running
        onTriggered: route.inventory()
    }
    Process {
        id: listing
        stdout: SplitParser {
            onRead: line => {
                try {
                    const rows = JSON.parse(line).devices;
                    if (!Array.isArray(rows)) return;
                    route.applyInventory(rows.filter(output => /^[1-9][0-9]{0,19}$/.test(output.serial)
                        && typeof output.name === "string"));
                } catch (_) {}
            }
        }
        onExited: (code, status) => { if (code !== 0 || status !== 0) route.applyInventory([]); }
    }
    function applyInventory(verified) {
        choices = verified;
        if (lease.running && !available) {
            stop();
            phase = "lost";
        }
    }
    Process {
        id: lease
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => { if (line === "CONNECTED" && route.phase === "starting") route.phase = "live"; }
        }
        onExited: _code => { if (route.phase !== "off") route.phase = "lost"; }
    }
}
