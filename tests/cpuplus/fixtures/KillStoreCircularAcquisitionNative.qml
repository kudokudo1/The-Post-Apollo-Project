import QtQuick
import Quickshell
import "services/kill" as KillBackend

// Real read-only census and mini probes through the production singleton.
// Verify the actual startup default and explicit legacy override in disposable
// CI; normal polling remains disabled, no compositor probe is launched.
ShellRoot {
    id: root
    readonly property bool armed: Quickshell.env("POST_APOLLO_CPU_KILL_SMOKE") === "CI_DISPOSABLE_ONLY"
    readonly property var target: JSON.parse(Quickshell.env("POST_APOLLO_KILL_INSPECTION_CHILD") || "[]")
    readonly property var store: KillBackend.KillStore
    readonly property var sampler: store.telemetry
    readonly property var graph: store.graphController
    readonly property var peer: store.cpuGraphController
    readonly property bool expectLegacy: Quickshell.env("POST_APOLLO_LEGACY_MINI_HISTORY") === "1"
    property int phase: 0
    property int ticks: 0
    property int baseline: 0
    property var firstFrame: []
    property bool done: false

    function check(ok, label) {
        if (ok) return true;
        console.error("KILL_RING_ACQUISITION_NATIVE_FAIL " + label + " phase=" + phase
            + " revision=" + store.graphState.taskMiniHistoryRevision
            + " snapshot=" + sampler.snapshotError);
        done = true;
        Qt.quit();
        return false;
    }

    function liveTarget() {
        return store.rows.find(row => row.pid === target[0] && row.startTicks === target[1]);
    }

    function settled(kind) {
        return kind === "mini" ? !sampler.miniProbeLoading && sampler.miniStreamsPending===0
            : !sampler.snapshotLoading && sampler.snapshotStreamsPending===0;
    }

    function exclusive() {
        const state = store.graphState;
        return graph.miniHistoryBank !== null && peer.miniHistoryBank === null
            && Object.keys(state.taskMiniCpuHistories).length === 0
            && Object.keys(state.taskMiniHunterMetricHistories).length === 0
            && Object.keys(state.taskMiniCpuIdentityHistories).length === 0
            && store.cpuGraphState.taskMiniHistoryRevision === state.taskMiniHistoryRevision;
    }

    Timer {
        interval: 80
        running: root.armed && !root.done
        repeat: true
        onTriggered: {
            root.ticks += 1;
            if (root.ticks > 250) { root.check(false, "bounded real ring lifecycle"); return; }
            if (root.phase === 0) {
                if (!root.check(root.target.length===3 && !store.collectionEnabled
                        && store.circularMiniCandidateEnabled === !root.expectLegacy
                        && graph.circularMiniEnabled === !root.expectLegacy
                        && peer.circularMiniEnabled === !root.expectLegacy
                        && !store.miniProbeNeeded,
                        "actual startup storage selection")) return;
                root.baseline = store.graphState.taskMiniHistoryRevision;
                sampler.refreshSnapshot();
                root.phase = root.expectLegacy ? 7 : 1;
            } else if (root.phase === 1 && root.settled("snapshot")) {
                const row = root.liveTarget();
                if (!root.check(row && root.exclusive()
                        && graph.circularProcessHistory(row,"cpu").length===1
                        && store.graphState.taskMiniHistoryRevision===root.baseline+1,
                        "real census reaches exclusive ring")) return;
                root.firstFrame = graph.circularProcessHistory(row,"cpu");
                sampler.refreshSnapshot();
                root.phase = 2;
            } else if (root.phase === 2 && root.settled("snapshot")) {
                const row = root.liveTarget();
                if (!root.check(row && root.exclusive()
                        && peer.circularProcessHistory(row,"cpu").length===2
                        && root.firstFrame.length===1
                        && store.graphState.taskMiniHistoryRevision===root.baseline+2,
                        "second census shared read and immutable frame")) return;
                store.cpuVisible = true;
                if (!root.check(!store.miniProbeNeeded, "census replaces redundant mini")) return;
                // Exercise the opt-in mini path (POST_APOLLO_MINI_PROBE=1).
                store.legacyMiniDemand = true;
                if (!root.check(store.miniProbeNeeded, "real mini demand")) return;
                sampler.refreshSnapshot();
                root.phase = 3;
            } else if (root.phase === 3 && root.settled("snapshot")) {
                if (!root.check(root.liveTarget() && root.exclusive()
                        && store.graphState.taskMiniHistoryRevision===root.baseline+2,
                        "census does not double-write during mini demand")) return;
                // This disposable witness manually acquires with normal
                // polling disabled. Do not override production admission.
                if (!root.check(!sampler.miniCollectionAllowed,
                        "manual fixture starts disarmed")) return;
                sampler.miniCollectionAllowed = true;
                sampler.refreshMiniProbe(store.miniRequestForRows(store.rows));
                root.phase = 4;
            } else if (root.phase === 4 && root.settled("mini")) {
                const row = root.liveTarget();
                if (!root.check(row && root.exclusive()
                        && peer.circularProcessHistory(row,"cpu").length===3
                        && store.graphState.taskMiniHistoryRevision===root.baseline+3,
                        "real mini acquisition reaches both readers")) return;
                sampler.refreshMiniProbe(store.miniRequestForRows(store.rows));
                root.phase = 5;
            } else if (root.phase === 5 && root.settled("mini")) {
                const row = root.liveTarget();
                if (!root.check(row && root.exclusive(), "shared ring remains exclusive")) return;
                const cpu = graph.circularProcessHistory(row,"miniCpu");
                const favorite = {_favoriteRecord:true,_favoriteType:"task",
                    _favoriteKey:"task|"+encodeURIComponent(graph.persistentIdentity(row)),_sourceItem:row};
                const stats = graph.circularCpuStats(row);
                const peak = Math.max.apply(null,cpu);
                const avg = cpu.reduce((sum,value)=>sum+value,0)/cpu.length;
                if (!root.check(cpu.length===4 && stats && stats.peak===peak
                        && Math.abs(stats.average-avg)<0.000001
                        && graph.miniCpuHistory(favorite).join(",")===cpu.join(",")
                        && peer.miniCpuHistoryByIdentity("",row).join(",")===cpu.join(",")
                        && graph.miniHunterHistoryForMetric(row,"io").length>=1
                        && store.graphState.taskMiniHistoryRevision===root.baseline+4,
                        "real Favorite, Hunter, peer and observed IO reads")) return;
                sampler.miniCollectionAllowed = Qt.binding(function() {
                    return store.collectionEnabled && store.miniProbeNeeded;
                });
                if (!root.check(!sampler.miniCollectionAllowed
                        && sampler.telemetryResourceUsage().miniCpuEntries===0
                        && sampler.telemetryResourceUsage().miniIoEntries===0,
                        "manual fixture restored admission and released caches")) return;
                store.cpuVisible = false;
                store.circularMiniCandidateEnabled = false;
                if (!root.check(graph.miniHistoryBank===null && !peer.circularMiniEnabled,
                        "explicit rollback clears candidate")) return;
                sampler.refreshSnapshot();
                root.phase = 6;
            } else if (root.phase === 7 && root.settled("snapshot")) {
                const row = root.liveTarget();
                if (!root.check(row && graph.miniHistoryBank===null
                        && !graph.circularMiniEnabled && !peer.circularMiniEnabled
                        && store.graphState.taskMiniCpuHistories["pid:"+row.pid].length===1
                        && store.graphState.taskMiniHistoryRevision===root.baseline+1,
                        "explicit startup legacy override receives actual census")) return;
                console.log("KILL_RING_STARTUP_LEGACY_NATIVE_PASS");
                root.done = true;
                Qt.quit();
            } else if (root.phase === 6 && root.settled("snapshot")) {
                const row = root.liveTarget();
                if (!root.check(row && graph.miniHistoryBank===null
                        && store.graphState.taskMiniCpuHistories["pid:"+row.pid].length===1
                        && store.graphState.taskMiniHistoryRevision===root.baseline+5,
                        "real legacy publication after rollback")) return;
                console.log("KILL_RING_ACQUISITION_NATIVE_PASS");
                root.done = true;
                Qt.quit();
            }
        }
    }

    Component.onCompleted: if (!armed) Qt.quit()
}
