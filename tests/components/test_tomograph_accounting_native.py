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
import "components" as Shared
import "services/tomograph/ActivityHistory.js" as History

ShellRoot {
    id: host
    property int reads: 0
    property int phase: 0
    property int ticks: 0
    property var selfBank: History.create()
    property var selfAccounting: History.createSelfAccounting()
    property var selfIntervalBaseline: null
    property var selfIntervalCurrent: null
    property bool selfMounted: false
    property int selfReads: 0
    property int spaceReads: 0
    property bool spaceMounted: false
    property var spaceLatest: null
    property var spaceReference: null
    function spaceReport() {
        spaceReads++
        const n=spaceReads
        const a={attempts:n,exits:n,zeroExits:n,nonzeroExits:0,streamCallbacks:n,handlerTimed:n,handlerMs:5*n,clockRejects:0}
        return {lifetime:"fixture",paths:{kp:a,solarWind:a,magneticField:a,solarFlux:a},kpRows:4-n}
    }
    property int weatherReads: 0
    property bool weatherMounted: false
    property var weatherLatest: null
    property var weatherReference: null
    function weatherReport() {
        weatherReads++
        const n=weatherReads
        const a={attempts:2*n,exits:2*n,zeroExits:n,nonzeroExits:n,streamCallbacks:2*n,acceptedStreams:n,discardedStreams:n,handlerTimed:n,handlerMs:5*n,clockRejects:0}
        const empty={attempts:0,exits:0,zeroExits:0,nonzeroExits:0,streamCallbacks:0,acceptedStreams:0,discardedStreams:0,handlerTimed:0,handlerMs:0,clockRejects:0}
        return {lifetime:"fixture",paths:{primary:a,fallback:empty,airQuality:empty},hourlyRows:4-weatherReads,dailyRows:2,aqiRows:0,weatherLoading:false,aqiLoading:false}
    }
    property int systemReads: 0
    property var systemLatest: null
    property var systemReference: null
    property bool systemMounted: false
    function systemReport() {
        systemReads++
        const n=systemReads*2
        return {lifetime:"fixture",attempts:n,successful:n,failed:0,expired:0,timed:n,totalMs:n*5,clockRejects:0,thermalRows:8-systemReads,fanRows:0,systemRows:2,loading:false,custodyPending:false,maxMs:5,lastMs:5}
    }
    function readSelfAccounting() {
        const result=History.resourceUsage(selfBank)
        result.usage.observation=History.selfAccountingReport(selfAccounting)
        selfIntervalCurrent={atMs:1000+1000*selfReads,observation:result.usage.observation}
        selfReads++
        History.accountRead(selfAccounting,0,2)
        return result
    }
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
        const button=findButton(host.phase>=22 ? spaceLoader.item : host.phase>=18 ? weatherLoader.item : host.phase>=14 ? systemLoader.item : host.phase>=8 ? selfLoader.item : pane,label)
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
        Loader {
            id: selfLoader
            anchors.fill: parent
            active: host.selfMounted
            sourceComponent: Widgets.TomographResourcePane {
                selfView: true
                subjectLocked: true
                selfReader: function() { return host.readSelfAccounting() }
                selfIntervalReport: History.selfInterval(host.selfIntervalBaseline,host.selfIntervalCurrent)
                selfComparisonRows: History.selfComparisonReadings(host.selfIntervalBaseline,host.selfIntervalCurrent)
                selfLatestTime: host.selfIntervalCurrent ? String(host.selfIntervalCurrent.atMs) : ""
                selfBaselineTime: host.selfIntervalBaseline ? String(host.selfIntervalBaseline.atMs) : ""
                selfCanSetBaseline: !!host.selfIntervalCurrent
                onSelfBaselineRequested: host.selfIntervalBaseline=host.selfIntervalCurrent
                onSelfBaselineCleared: host.selfIntervalBaseline=null
            }
        }
        Loader {
            id: spaceLoader
            anchors.fill: parent
            active: host.spaceMounted
            sourceComponent: Widgets.TomographWeatherResourcePane {
                spaceView: true
                reader: function() { return host.spaceReport() }
                latestReading: host.spaceLatest
                savedReference: host.spaceReference
                onCaptured: snapshot => host.spaceLatest=snapshot
                onBaselineRequested: host.spaceReference=host.spaceLatest
                onClearRequested: host.spaceReference=null
            }
        }
        Loader {
            id: weatherLoader
            anchors.fill: parent
            active: host.weatherMounted
            sourceComponent: Widgets.TomographWeatherResourcePane {
                reader: function() { return host.weatherReport() }
                latestReading: host.weatherLatest
                savedReference: host.weatherReference
                onCaptured: snapshot => host.weatherLatest=snapshot
                onBaselineRequested: host.weatherReference=host.weatherLatest
                onClearRequested: host.weatherReference=null
            }
        }
        Loader {
            id: systemLoader
            anchors.fill: parent
            active: host.systemMounted
            sourceComponent: Widgets.TomographSystemResourcePane {
                reader: function() { return host.systemReport() }
                latestReading: host.systemLatest
                savedReference: host.systemReference
                onCaptured: snapshot => host.systemLatest=snapshot
                onBaselineRequested: host.systemReference=host.systemLatest
                onClearRequested: host.systemReference=null
            }
        }
        // Isolated material fixture: no impact on accounting pane inputs.
        Shared.PlasticTopDeck {
            id: materialDeck
            width: 536
            height: 116
            railX: 11
            railY: 65
            railWidth: 480
            railHeight: 48
            z: -1
        }
        Widgets.TomographTelemetryResourcePane {
            id: pane
            visible: host.phase<8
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
                if (!host.check(Qt.colorEqual(materialDeck.color,"#19171F")
                    && Qt.colorEqual(materialDeck.border.color,"#3D3746")
                    && materialDeck.height===116 && materialDeck.railHeight===48,
                    "opaque plastic deck preserves established material and dimensions")) return
                const recess=Array.from(materialDeck.children).find(item=>item.objectName==="plasticTopDeckRecess")
                const seam=Array.from(materialDeck.children).find(item=>item.objectName==="plasticTopDeckScreenSeam")
                if (!host.check(!!recess && !!seam && recess.x===8 && recess.y===62
                    && recess.width===486 && recess.height===54
                    && seam.y+seam.height===materialDeck.height,
                    "recess tracks control geometry and screen seam is at lower edge")) return
                if (!host.check(host.reads===0,"no startup read")) return
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.check(host.reads===1 && pane.snapshot.status==="observed","manual read")) return
                host.phase=1
                return
            case 1:
                if (!host.check(pane.overviewRows.length===6,"six overview rows")) return
                if (!host.activate("EVIDENCE")) return
                host.phase=2
                return
            case 2:
                if (!host.check(pane.viewMode==="detail" && host.reads===1,"detail without read")) return
                if (!host.activate("COMPARE")) return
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
                if (!host.activate("EXECUTION")) return
                host.phase=7
                return
            case 7:
                if (!host.check(pane.viewMode==="overview" && pane.overviewRows.length===6 && host.reads===2,"return to overview")) return
                if (!host.activate("MEMORY")) return
                if (!host.check(pane.viewMode==="memory" && host.reads===2,"memory view without new read")) return
                host.selfMounted=true
                host.phase=8
                return
            case 8:
                if (!selfLoader.item) return
                if (!host.check(host.selfReads===0,"self mount without read")) return
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.check(host.selfReads===1 && selfLoader.item.selfSnapshot.status==="observed","self manual read")) return
                host.phase=9
                return
            case 9:
                if (!host.activate("EXECUTION")) return
                if (!host.check(selfLoader.item.selfInstrument==="execution" && host.selfReads===1,"self execution without read")) return
                if (!host.activate("COMPARE")) return
                if (!host.check(selfLoader.item.selfInstrument==="compare" && host.selfReads===1,"self compare without read")) return
                if (!host.activate("SET BASELINE")) return
                if (!host.check(host.selfIntervalBaseline!==null && host.selfReads===1,"self baseline capture")) return
                host.selfMounted=false
                host.phase=10
                return
            case 10:
                if (selfLoader.item) return
                if (!host.check(host.selfIntervalBaseline!==null,"baseline survives pane destruction")) return
                History.append(host.selfBank,"soundBusy",true,1500)
                History.accountReport(host.selfAccounting,true,0,3)
                History.accountElapsed(host.selfAccounting.projectionTiming,0,4)
                host.selfMounted=true
                host.phase=11
                return
            case 11:
                if (!selfLoader.item) return
                if (!host.check(host.selfReads===1 && selfLoader.item.selfBaselineTime==="1000","baseline restored without read")) return
                if (!host.activate("COMPARE")) return
                if (!host.activate("READ ACCOUNTING")) return
                host.phase=12
                return
            case 12: {
                const result=selfLoader.item.selfIntervalReport
                if (!host.check(result.status==="observed" && result.elapsedMs===1000 && result.counts.reports===1 && result.counts.reads===1,"self interval counts")) return
                if (!host.check(result.rows[2].totalMs===4 && result.rows[2].rate===1 && result.rows[4].totalMs===null,"self interval timing")) return
                const pair=selfLoader.item.selfComparisonRows[0].metrics[0]
                if (!host.check(pair.reference===0 && pair.latest===1 && pair.difference===1,"self reference/latest/difference")) return
                if (!host.activate("CLEAR")) return
                host.phase=13
                return
            }
            case 13:
                if (!host.check(host.selfIntervalBaseline===null && host.selfReads===2 && selfLoader.item.selfIntervalReport.status==="no-pair","self clear without read")) return
                host.selfMounted=false
                host.systemMounted=true
                host.phase=14
                return
            case 14:
                if (!systemLoader.item) return
                if (!host.check(host.systemReads===0,"system mount without read")) return
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.activate("COMPARE")) return
                if (!host.activate("SET BASELINE")) return
                if (!host.check(host.systemReads===1 && host.systemReference!==null,"system baseline without extra read")) return
                host.systemMounted=false
                host.phase=15
                return
            case 15:
                if (systemLoader.item) return
                host.systemMounted=true
                host.phase=16
                return
            case 16:
                if (!systemLoader.item) return
                if (!host.check(host.systemReads===1 && systemLoader.item.savedReference!==null,"system baseline survives pane destruction")) return
                if (!host.activate("COMPARE")) return
                if (!host.activate("READ ACCOUNTING")) return
                host.phase=17
                return
            case 17:
                if (!host.check(systemLoader.item.interval.status==="observed" && systemLoader.item.interval.rows[0].metrics[0].difference===2 && systemLoader.item.interval.rows[2].metrics[0].difference===-1,"system comparison")) return
                if (!host.activate("CLEAR")) return
                if (!host.check(host.systemReference===null && host.systemReads===2,"system clear without read")) return
                host.systemMounted=false
                host.weatherMounted=true
                host.phase=18
                return
            case 18:
                if (!weatherLoader.item) return
                if (!host.check(host.weatherReads===0,"weather mount without read")) return
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.check(host.weatherReads===1 && weatherLoader.item.reading && weatherLoader.item.reading.paths.primary.nonzeroExits===1 && weatherLoader.item.reading.paths.fallback.attempts===0 && weatherLoader.item.reading.hourlyRows===3,"weather manual accounting")) return
                if (!host.activate("COMPARE")) return
                if (!host.activate("SET BASELINE")) return
                if (!host.check(host.weatherReads===1 && host.weatherReference!==null,"weather baseline without extra read")) return
                host.weatherMounted=false
                host.phase=19
                return
            case 19:
                if (weatherLoader.item) return
                host.weatherMounted=true
                host.phase=20
                return
            case 20:
                if (!weatherLoader.item) return
                if (!host.check(host.weatherReads===1 && weatherLoader.item.savedReference!==null,"weather baseline survives pane destruction")) return
                if (!host.activate("COMPARE")) return
                if (!host.activate("READ ACCOUNTING")) return
                host.phase=21
                return
            case 21:
                if (!host.check(weatherLoader.item.interval.status==="observed" && weatherLoader.item.interval.rows[0].metrics[0].difference===2 && weatherLoader.item.interval.rows[3].metrics[0].difference===-1,"weather interval")) return
                if (!host.activate("CLEAR")) return
                if (!host.check(host.weatherReference===null && host.weatherReads===2,"weather clear without read")) return
                host.weatherMounted=false
                host.spaceMounted=true
                host.phase=22
                return
            case 22:
                if (!spaceLoader.item) return
                if (!host.check(host.spaceReads===0,"space mount without read")) return
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.check(spaceLoader.item.providerRows.length===4 && spaceLoader.item.reading.kpRows===3,"four space providers")) return
                if (!host.activate("COMPARE")) return
                if (!host.activate("SET BASELINE")) return
                host.phase=23
                return
            case 23:
                if (!host.activate("READ ACCOUNTING")) return
                if (!host.check(spaceLoader.item.interval.status==="observed" && spaceLoader.item.interval.rows[3].metrics[0].difference===1 && spaceLoader.item.interval.rows[4].metrics[0].difference===-1,"space comparison")) return
                if (!host.activate("CLEAR")) return
                if (!host.check(host.spaceReference===null && host.spaceReads===2,"space clear without read")) return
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
    for name in ("TomographTelemetryResourcePane.qml","TomographExecutionOverview.qml","TomographExecutionInterval.qml","TomographComparisonReadings.qml","TomographTelemetryMemoryPane.qml","TomographResourcePane.qml","TomographDetailHistoryPane.qml","TomographSystemResourcePane.qml","TomographWeatherResourcePane.qml"):
        shutil.copyfile(ROOT/"widgets"/name, base/"widgets"/name)
    shutil.copyfile(ROOT/"services/tomograph/ResourceAccounting.js", base/"services/tomograph/ResourceAccounting.js")
    shutil.copyfile(ROOT/"services/tomograph/ActivityHistory.js", base/"services/tomograph/ActivityHistory.js")
    shutil.copyfile(ROOT/"services/tomograph/SystemAccounting.js", base/"services/tomograph/SystemAccounting.js")
    shutil.copyfile(ROOT/"services/tomograph/WeatherAccounting.js", base/"services/tomograph/WeatherAccounting.js")
    shutil.copyfile(ROOT/"services/tomograph/SpaceAccounting.js", base/"services/tomograph/SpaceAccounting.js")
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
    expected_steps = ("phase=0 button=READ ACCOUNTING", "phase=1 button=EVIDENCE",
                      "phase=2 button=COMPARE", "phase=3 button=SET BASELINE",
                      "phase=4 button=READ ACCOUNTING", "phase=5 button=CLEAR",
                      "phase=6 button=EXECUTION", "phase=7 button=MEMORY", "phase=8 button=READ ACCOUNTING",
                      "phase=9 button=EXECUTION", "phase=9 button=COMPARE", "phase=9 button=SET BASELINE", "phase=11 button=COMPARE", "phase=11 button=READ ACCOUNTING",
                      "phase=12 button=CLEAR", "phase=14 button=READ ACCOUNTING", "phase=14 button=COMPARE", "phase=14 button=SET BASELINE", "phase=16 button=COMPARE", "phase=16 button=READ ACCOUNTING", "phase=17 button=CLEAR", "phase=18 button=READ ACCOUNTING", "phase=18 button=COMPARE", "phase=18 button=SET BASELINE", "phase=20 button=COMPARE", "phase=20 button=READ ACCOUNTING", "phase=21 button=CLEAR", "phase=22 button=READ ACCOUNTING", "phase=22 button=COMPARE", "phase=22 button=SET BASELINE", "phase=23 button=READ ACCOUNTING", "phase=23 button=CLEAR")
    if result.returncode or any("TOMOGRAPH_NATIVE_STEP "+step not in result.stdout for step in expected_steps) or "TOMOGRAPH_NATIVE_PASS" not in result.stdout or "TOMOGRAPH_NATIVE_FAIL" in result.stdout or "Error: Insufficient arguments" in result.stdout:
        raise SystemExit("Native Tomograph accounting witness failed")
