import QtQuick
import Quickshell
import Quickshell.Io

// One read-only request per deck, for all its currently floating sidecars.
// Poll fast only during the verified native move; no permanent desktop scan.
Scope {
    id: watcher
    required property var hosts
    readonly property var visibleHosts: hosts.filter(host => host?.visible)
    readonly property bool watching: !!Quickshell.env("SWAYSOCK") && visibleHosts.length > 0
    readonly property bool moving: watching && visibleHosts.some(host => host.nativeDockTracking)
    onWatchingChanged: if (watching) Qt.callLater(read)
    onMovingChanged: if (moving) Qt.callLater(read)
    function read() {
        if (!watching || geometry.running) return;
        geometry.activeHosts = visibleHosts.map(host => ({host, epoch:host.shapeEpoch}));
        geometry.exec(["swaymsg", "-r", "-t", "get_tree"]);
    }
    // Near display cadence only while the verified sidecar move is active.
    // read() still admits one in-flight compositor request across all hosts.
    Timer { interval: watcher.moving ? 20 : 150; repeat:true; running: watcher.watching; onTriggered: watcher.read() }
    Process {
        id: geometry
        property var activeHosts: []
        stdout: StdioCollector { id: reply }
        onExited: (code, _status) => {
            for (const item of activeHosts) item.host?.acceptPortTree(code === 0 ? reply.text : "",item.epoch);
        }
    }
}
