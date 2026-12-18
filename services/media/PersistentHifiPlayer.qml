import QtQuick
import Quickshell
import Quickshell.Io
import "HifiSetupPolicy.js" as OutputPolicy

Scope {
    id: player
    required property string role
    property bool observing: false
    property var output: null
    property string musicFolder: ""
    property string peer: ""
    property string message: ""
    property string state: "idle"
    readonly property bool ready: observing && state === "ready" && peer !== ""
    readonly property bool starting: worker.running && worker.ensureOperation
    readonly property bool canStart: observing && !!OutputPolicy.outputTuple(output)
        && (role === "radio" || !!musicFolder) && state !== "existing-unverified"
    function run(ensure) {
        if (!observing || worker.running || (ensure && !canStart)) return false;
        const args = ["/usr/bin/python3", "-B",
            Quickshell.shellPath("scripts/media/hifi_persistent_player.py"),
            ensure ? "ensure" : "probe", role];
        if (ensure) {
            const target = OutputPolicy.outputTuple(output);
            args.push("--sink",target.name,"--serial",String(target.serial));
            if (role === "library") args.push("--folder",musicFolder);
        }
        worker.ensureOperation = ensure;
        worker.exec(args);
        return true;
    }
    onObservingChanged: if (!observing) { peer = ""; state = "idle"; }
    Timer {
        interval: 1800
        repeat: true
        triggeredOnStart: true
        running: player.observing
        onTriggered: player.run(false)
    }
    Process {
        id: worker
        property bool ensureOperation: false
        stdout: StdioCollector { id: reply }
        onExited: (exitCode, exitStatus) => {
            if (!player.observing) return;
            let data = null;
            try { if (exitCode === 0 && exitStatus === 0) data = JSON.parse(reply.text); } catch (_) {}
            const peer = String(data?.peer || "");
            player.peer = data?.state === "ready" && /^[0-9]+:[0-9]+$/.test(peer) ? peer : "";
            player.state = player.peer ? "ready" : data?.state === "ready" ? "unavailable" : (data?.state || "unavailable");
            player.message = String(data?.message || "Dedicated player could not be verified");
        }
    }
}
