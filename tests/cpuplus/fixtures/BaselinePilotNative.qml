import QtQuick
import Quickshell
import "services/system"

ShellRoot {
    id: smoke
    property string phase: "normal"
    property bool done: false
    property int ticks: 0
    function report(stage, pilot) {
        console.warn("BASELINE_NATIVE_STAGE=" + stage + " state=" + pilot.state
            + " active=" + pilot.active + " received=" + (pilot.owner ? pilot.owner.received : 0)
            + " rejected=" + (pilot.owner ? pilot.owner.rejected : 0)
            + " stderr=" + pilot.stderrSeen);
    }
    readonly property bool armed: Quickshell.env("POST_APOLLO_BASELINE_PILOT") === "DISPOSABLE_ONLY"
    function fail(reason) {
        if (done) return;
        done = true;
        console.error("BASELINE_NATIVE_FAIL // " + reason);
        Qt.quit();
    }
    BaselinePilotOwner {
        id: normal
        onCompleted: outcome => {
            if (smoke.done) return;
            smoke.report("normal-completed", normal);
            const rows = history();
            if (outcome !== "complete" || active || rows.length !== 3
                    || rows[0].sequence !== 4 || rows[2].sequence !== 6
                    || !Number.isFinite(rows[2].values.taskCreationsPerSecond)
                    || start(100,2,1000,3)) {
                smoke.fail("normal lifecycle or history: " + outcome);
                return;
            }
            console.warn("BASELINE_NATIVE_NORMAL_PASS");
            smoke.phase = "stop";
            if (!stopped.start(200,100,1000,8)) smoke.fail("stop session start");
        }
    }
    BaselinePilotOwner {
        id: stopped
        onCompleted: outcome => {
            if (smoke.done) return;
            smoke.report("stop-completed", stopped);
            if (outcome !== "operator" || active || history().length < 1
                    || history().length >= 100 || start(100,2,1000,3)) {
                smoke.fail("stop lifecycle: " + outcome);
                return;
            }
            console.warn("BASELINE_NATIVE_STOP_PASS");
            smoke.done = true;
            console.warn("BASELINE_NATIVE_PASS");
            Qt.quit();
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: smoke.armed && smoke.phase === "stop" && !smoke.done
        onTriggered: {
            if (stopped.active && !stopped.stopRequested && stopped.history().length >= 1) {
                smoke.report("request-stop", stopped);
                stopped.requestStop("operator");
            }
        }
    }
    Timer {
        interval: 12000
        running: smoke.armed && !smoke.done
        onTriggered: smoke.fail("native deadline")
    }
    // Defer startup until the configuration event loop is running.
    Timer {
        interval: 1
        running: smoke.armed
        repeat: false
        onTriggered: {
            console.warn("BASELINE_NATIVE_STAGE=starting");
            if (!normal.start(100,6,1000,3)) smoke.fail("normal session start");
            else smoke.report("normal-started", normal);
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: smoke.armed && !smoke.done
        onTriggered: {
            if (++smoke.ticks <= 12)
                smoke.report("heartbeat-" + smoke.ticks, smoke.phase === "normal" ? normal : stopped);
        }
    }
    Component.onCompleted: {
        console.warn("BASELINE_NATIVE_STAGE=fixture-loaded armed=" + armed);
        if (!armed) fail("not armed");
    }
}
