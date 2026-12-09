import QtQuick
import Quickshell
import "services/system" as System

// Real collector, disposable CI only. Never issues a process-control command.
ShellRoot {
    id: root
    readonly property bool armed: Quickshell.env("POST_APOLLO_CPU_KILL_SMOKE") === "CI_DISPOSABLE_ONLY"
    readonly property var target: JSON.parse(Quickshell.env("POST_APOLLO_KILL_INSPECTION_CHILD") || "[]")
    property int phase: 0
    property int ticks: 0
    property int miniCount: 0
    property int snapshotCount: 0
    property var lastMini: []
    property var lastSnapshot: []
    property double lastSequence: 0
    property bool done: false

    System.ProcessTelemetry {
        id: sampler
        historyMode: "ring:mini:enabled"
        onMiniProbeReady: function(rows) {
            root.miniCount += 1;
            root.lastMini = rows;
        }
        onSnapshotReady: function(rows) {
            root.snapshotCount += 1;
            root.lastSnapshot = rows;
        }
    }

    function check(ok, label) {
        if (ok) return true;
        console.error("TELEMETRY_ACQUISITION_NATIVE_FAIL " + label
            + " phase=" + phase + " mini=" + miniCount + " snapshot=" + snapshotCount
            + " pending=" + sampler.miniStreamsPending + "/" + sampler.snapshotStreamsPending);
        done = true;
        Qt.quit();
        return false;
    }

    function miniRequest(birth) {
        return [{pid:target[0],startTicks:birth,comm:target[2],fallbackCpu:0}];
    }

    function miniSettled() {
        return !sampler.miniProbeLoading && sampler.miniStreamsPending === 0;
    }

    function censusSettled() {
        return !sampler.snapshotLoading && sampler.snapshotStreamsPending === 0;
    }

    function exact(rows) {
        return rows.some(row => row.pid === target[0] && row.startTicks === target[1]);
    }

    Timer {
        interval: 50
        running: root.armed && !root.done
        repeat: true
        onTriggered: {
            root.ticks += 1;
            if (root.ticks > 400) { root.check(false, "bounded settlement"); return; }
            if (root.phase === 0) {
                if (!root.check(root.target.length===3, "fixture identity")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                root.lastSequence = sampler.historyRequestSequence;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                if (!root.check(root.lastSequence===1 && sampler.historyRequestSequence===1,
                        "overlap blocked at launch")) return;
                root.phase = 1;
            } else if (root.phase === 1 && root.miniSettled()) {
                if (!root.check(root.miniCount===1 && root.exact(root.lastMini),
                        "first real mini delivery")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                if (!root.check(sampler.historyRequestSequence===2, "second launch")) return;
                root.phase = 2;
            } else if (root.phase === 2 && root.miniSettled()) {
                if (!root.check(root.miniCount===2 && root.exact(root.lastMini),
                        "second real mini delivery")) return;
                if (!root.check(sampler.telemetryResourceUsage().miniCpuEntries>0,
                        "mini cache populated")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                sampler.miniCollectionAllowed = false;
                if (!root.check(sampler.telemetryResourceUsage().miniCpuEntries===0
                        && sampler.telemetryResourceUsage().miniIoEntries===0,
                        "inactive mini caches released")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                if (!root.check(sampler.historyRequestSequence===3, "inactive launch refused")) return;
                sampler.miniCollectionAllowed = true;
                sampler.historyMode = "ring:snapshot:enabled";
                sampler.historyMode = "ring:mini:enabled";
                root.phase = 3;
            } else if (root.phase === 3 && root.miniSettled()) {
                if (!root.check(root.miniCount===2 && sampler.historyRequestSequence===3
                        && sampler.telemetryResourceUsage().miniCpuEntries===0
                        && sampler.telemetryResourceUsage().miniIoEntries===0,
                        "stale real delivery suppressed and cache remains released")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]+1));
                root.phase = 4;
            } else if (root.phase === 4 && root.miniSettled()) {
                if (!root.check(root.miniCount===3 && root.lastMini.length===0
                        && sampler.historyRequestSequence===4, "wrong birth settles empty")) return;
                sampler.historyMode = "ring:snapshot:enabled";
                sampler.refreshSnapshot();
                sampler.refreshSnapshot();
                if (!root.check(sampler.historyRequestSequence===5, "shared sequence and census overlap")) return;
                root.phase = 5;
            } else if (root.phase === 5 && root.censusSettled()) {
                if (!root.check(root.snapshotCount===1 && root.exact(root.lastSnapshot),
                        "first real census delivery")) return;
                sampler.refreshSnapshot();
                root.phase = 6;
            } else if (root.phase === 6 && root.censusSettled()) {
                if (!root.check(root.snapshotCount===2 && root.exact(root.lastSnapshot)
                        && sampler.historyRequestSequence===6, "second real census delivery")) return;
                sampler.historyMode = "ring:mini:enabled";
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                if (!root.check(sampler.historyRequestSequence===7
                        && sampler.expireMiniAcquisition(), "expire real owned mini request")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                if (!root.check(sampler.historyRequestSequence===7,
                        "expired request blocks reuse until drain")) return;
                root.phase = 7;
            } else if (root.phase === 7 && root.miniSettled()) {
                if (!root.check(root.miniCount===3 && sampler.miniProbeError==="Mini acquisition timed out",
                        "expired real mini cannot publish")) return;
                sampler.refreshMiniProbe(root.miniRequest(root.target[1]));
                root.phase = 8;
            } else if (root.phase === 8 && root.miniSettled()) {
                if (!root.check(root.miniCount===4 && root.exact(root.lastMini)
                        && sampler.historyRequestSequence===8 && !sampler.miniProbeError,
                        "fresh mini succeeds after cancellation drain")) return;
                console.log("TELEMETRY_ACQUISITION_NATIVE_PASS");
                root.done = true;
                Qt.quit();
            }
        }
    }
    Component.onCompleted: if (!armed) Qt.quit()
}
