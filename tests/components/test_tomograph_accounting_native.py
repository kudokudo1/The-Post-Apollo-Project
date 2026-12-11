#!/usr/bin/env python3
"""Native witness of actual Tomograph telemetry pane, using synthetic reads only."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_TOMOGRAPH_SMOKE") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")

SCENE = r"""
import QtQuick
import QtQuick.Window
import Quickshell
import "widgets" as Widgets

ShellRoot {
    id: host
    property int reads: 0
    property int phase: 0
    property int ticks: 0
    function check(ok, message) {
        if (!ok) {
            console.error("TOMOGRAPH_NATIVE_FAIL " + message)
            Qt.exit(1)
            return false
        }
        return true
    }
    function report() {
        reads++
        const c={attempts:reads*2,settled:reads*2,successful:reads*2,failed:0,expired:0,
            completionTiming:{lastMs:5,count:reads*2,totalMs:reads*10,maxMs:5,clockRejects:0}}
        const stream={present:false,stdoutUnits:0,stderrUnits:0}
        const u={accountingLifetime:"fixture",rowCount:0,snapshotCpuEntries:0,snapshotIoEntries:0,
            miniCpuEntries:0,miniIoEntries:0,detailRequestFields:0,detailBaselinePresent:false,
            snapshot:stream,mini:stream,detail:stream,acquisitionCounts:{snapshot:c,mini:c,detail:c}}
        return {ownerId:"kill-store",resourceId:"process-telemetry",status:"observed",usage:{primary:u,cpuDetail:u}}
    }
    function findButton(item, label) {
        if (item.label === label && item.visible && typeof item.leftClicked === "function") return item
        for (const child of item.children || []) {
            const found=findButton(child,label)
            if (found) return found
        }
        return null
    }
    function activate(label) {
        const button=findButton(pane,label)
        if (!button) return false
        console.warn("TOMOGRAPH_NATIVE_STEP phase="+host.phase+" button="+label)
        // ActionButton.leftClicked requires one mouseEvent argument.
        // The pane handlers ignore event data; invoke the real signal with null.
        button.leftClicked(null)
        return true
    }
    Window {
        visible: true
        width: 560
        height: 460
        Widgets.TomographTelemetryResourcePane {
            id: pane
            anchors.fill: parent
            reader: function() { return host.report() }
        }
    }
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            if (++host.ticks>80) { host.check(false,"timeout phase "+host.phase); return }
            switch(host.phase) {
            case 0:
                if (!host.check(host.reads===0,"no startup read")) return
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.check(host.reads===1 && pane.snapshot.status==="observed","manual read")) return
                host.phase=1
                return
            case 1:
                if (!host.check(pane.overviewRows.length===6,"six overview rows")) return
                if (!host.activate("DETAIL")) return
                host.phase=2
                return
            case 2:
                if (!host.check(pane.viewMode==="detail" && host.reads===1,"detail without read")) return
                if (!host.activate("INTERVAL")) return
                host.phase=3
                return
            case 3:
                if (!host.activate("SET BASELINE")) return
                if (!host.check(pane.accountingBaseline!==null && host.reads===1,"baseline capture")) return
                host.phase=4
                return
            case 4:
                if (!host.activate("READ ACCOUNTING")) return
                host.phase=5
                return
            case 5:
                if (!host.check(pane.intervalReport.status==="observed" && pane.intervalReport.rows.length===6,"interval result")) return
                if (!host.check(pane.intervalReport.rows[0].attempts===2 && pane.intervalReport.rows[0].handlerMs===10,"interval deltas")) return
                if (!host.activate("CLEAR")) return
                host.phase=6
                return
            case 6:
                if (!host.check(pane.accountingBaseline===null && host.reads===2,"clear without read")) return
                if (!host.activate("OVERVIEW")) return
                host.phase=7
                return
            case 7:
                if (!host.check(pane.viewMode==="overview" && pane.overviewRows.length===6 && host.reads===2,"return to overview")) return
                console.warn("TOMOGRAPH_NATIVE_PASS")
                Qt.quit()
                return
            }
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="tomograph-native-") as temp:
    base = Path(temp)
    shutil.copytree(ROOT/"components", base/"components")
    (base/"widgets").mkdir()
    (base/"services/tomograph").mkdir(parents=True)
    for name in ("TomographTelemetryResourcePane.qml","TomographExecutionOverview.qml","TomographExecutionInterval.qml"):
        shutil.copyfile(ROOT/"widgets"/name, base/"widgets"/name)
    shutil.copyfile(ROOT/"services/tomograph/ResourceAccounting.js", base/"services/tomograph/ResourceAccounting.js")
    qml = base/"smoke.qml"
    qml.write_text(SCENE)
    env = os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d = base/key
        d.mkdir(mode=0o700)
        env[key] = str(d)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", QS_DISABLE_FILE_WATCHER="1",
               WAYLAND_DISPLAY="", DISPLAY="")
    result = subprocess.run(["qs","-p",str(qml),"--no-color"], cwd=base, env=env,
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=25)
    print("Quickshell return code:", result.returncode, flush=True)
    print(result.stdout, flush=True)
    expected_steps = ("phase=0 button=READ ACCOUNTING", "phase=1 button=DETAIL",
                      "phase=2 button=INTERVAL", "phase=3 button=SET BASELINE",
                      "phase=4 button=READ ACCOUNTING", "phase=5 button=CLEAR",
                      "phase=6 button=OVERVIEW")
    if result.returncode or any("TOMOGRAPH_NATIVE_STEP "+step not in result.stdout for step in expected_steps) or "TOMOGRAPH_NATIVE_PASS" not in result.stdout or "TOMOGRAPH_NATIVE_FAIL" in result.stdout or "Error: Insufficient arguments" in result.stdout:
        raise SystemExit("Native Tomograph accounting witness failed")
