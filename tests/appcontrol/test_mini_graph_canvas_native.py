#!/usr/bin/env python3
"""Render the actual shared mini graph in a disposable Qt scene."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_MEMORY_UI_SMOKE") != "CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")

SCENE = r"""
import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/appcontrol" as Graphs
ShellRoot {
    id: host
    property var samples: [1, 3, 2, 4]
    property int phase: 0
    property int ticks: 0
    property int paintCount: 0
    property int beforeScroll: 0
    property var canvas: null
    property var detailCanvas: null
    property int detailPaintCount: 0
    property int beforeDetailPaint: 0
    function check(ok, message) {
        if (!ok) {
            console.error("CPU_P4B_CANVAS_FAIL " + message)
            Qt.exit(1)
            return false
        }
        return true
    }
    function findCanvases(item, list, name) {
        if (item.objectName === name) list.push(item)
        for (const child of item.children || []) findCanvases(child, list, name)
    }
    function hasPixels(item) {
        const target = item || canvas
        if (!target || !target.available) return false
        const ctx = target.getContext("2d")
        if (!ctx) return false
        const data = ctx.getImageData(0,0,target.width,target.height).data
        for (let i=3; i<data.length; i+=4)
            if (data[i]>0) return true
        return false
    }
    QtObject {
        id: fixtureGeometry
        function linePoints(values,w,h,range,slots,left,bottom) {
            return values.map((v,i)=>Qt.point(w-left-(values.length-1-i)*(w-left*2)/(slots-1),
                h-bottom-Math.min(1,v/range)*(h-bottom*2)))
        }
    }
    Window {
        visible: true
        width: 180
        height: 150
        Graphs.ProcessMiniGraph {
            id: graph
            width: 82
            height: 40
            x: 20
            y: 20
            geometry: fixtureGeometry
            taskIdentity: "synthetic"
            scrollDuration: 80
            readHistory: function() { return host.samples }
            readMetricHistory: function(key) {
                return host.samples.map(v=>v/(key==="cpu"?1:2))
            }
            metricRange: function(key) { return 5 }
        }
        Graphs.GraphPointTrace {
            id: detailTrace
            x: 20; y: 65; width: 132; height: 30
            points: graph.graphPoints
            slotCount: graph.historyLimit
            accent: graph.accent
            visible: graph.visible
        }
        Item {
            id: combiDetail
            x: 20; y: 105; width: 132; height: 40
            visible: graph.visible
            Repeater {
                model: graph.combiView ? graph.combiPoints : []
                delegate: Graphs.GraphPointTrace {
                    required property var modelData
                    anchors.fill: parent
                    points: modelData.points
                    slotCount: graph.historyLimit
                    accent: modelData.accent
                    fillExtra: 1.0
                    fillOpacity: 0.060
                    glowWidth: 6
                    glowOpacity: 0.18
                }
            }
        }
    }
    Connections {
        target: host.canvas
        function onPainted() { host.paintCount++ }
    }
    Connections {
        target: host.detailCanvas
        function onPainted() { host.detailPaintCount++ }
    }
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            host.ticks++
            if(host.ticks>80) {
                const tracks=[]
                host.findCanvases(combiDetail,tracks,"processDetailTraceCanvas")
                console.error("CPU_P4B_CANVAS_DIAG "+JSON.stringify({
                    phase:host.phase,paintCount:host.paintCount,beforeScroll:host.beforeScroll,
                    miniPixels:host.hasPixels(),combiView:graph.combiView,
                    historyLength:graph.historyValues.length,
                    series:graph.combiPoints.map(s=>({count:s.points.length,first:s.points[0],last:s.points[s.points.length-1]})),
                    tracks:tracks.map(surface=>({available:surface.available,visible:surface.visible,
                        width:surface.width,height:surface.height,pixels:host.hasPixels(surface),
                        pointCount:surface.parent.points.length,pointArray:Array.isArray(surface.parent.points)}))
                }))
                host.check(false,"timeout phase "+host.phase);return
            }
            switch(host.phase){
            case 0: {
                const canvases=[]
                host.findCanvases(graph,canvases,"processMiniTraceCanvas")
                if(!host.check(canvases.length===1,"exactly one trace surface"))return
                host.canvas=canvases[0]
                const detailSurfaces=[]
                host.findCanvases(detailTrace,detailSurfaces,"processDetailTraceCanvas")
                if(!host.check(detailSurfaces.length===1,"exactly one detail trace surface"))return
                host.detailCanvas=detailSurfaces[0]
                if(!host.hasPixels() || !host.hasPixels(host.detailCanvas))return
                if(!host.check(graph.historyValues.length===4,"normal frame retained"))return
                host.phase=1
                return
            }
            case 1:
                host.beforeScroll=host.paintCount
                graph.graphScrollOffset=1.5
                host.phase=2
                return
            case 2:
                if(!host.check(host.paintCount===host.beforeScroll,"translation alone does not repaint trace"))return
                graph.combiView=true
                graph.metricKey="combined"
                host.phase=3
                return
            case 3:
                if(host.paintCount<=host.beforeScroll || !host.hasPixels())return
                if(!host.check(graph.combiPoints.length===4 &&
                    graph.combiPoints.every(s=>s.points.length===4),"four aligned COMBI series"))return
                const tracks=[]
                host.findCanvases(combiDetail,tracks,"processDetailTraceCanvas")
                if(!host.check(tracks.length===4,"four detail track surfaces"))return
                if(!tracks.every(surface=>host.hasPixels(surface)))return
                graph.visible=false
                host.samples=[2,4,1,3,5]
                graph.historyRevision++
                host.phase=4
                return
            case 4:
                if(!host.check(graph.historyValues.length===0,"hidden frame cleared"))return
                graph.visible=true
                host.phase=5
                return
            case 5:
                if(!host.hasPixels() || !host.hasPixels(host.detailCanvas) || graph.historyValues.length!==5)return
                if(!host.check(graph.combiPoints.every(s=>s.points.length===5),"latest COMBI frame restored"))return
                // Exercise the full selected-history capacity and the CPU/score
                // recipe independently of the mini graph's short history.
                const full=[]
                for (let i=0;i<132;i++)
                    full.push(Qt.point(i, 15+9*Math.sin(i/8)))
                host.beforeDetailPaint=host.detailPaintCount
                detailTrace.slotCount=132
                detailTrace.fillExtra=1.4
                detailTrace.accent="#F2BE4E"
                detailTrace.points=full
                host.phase=6
                return
            case 6:
                if(host.detailPaintCount<=host.beforeDetailPaint || !host.hasPixels(host.detailCanvas))return
                if(!host.check(detailTrace.points.length===132,"full detail timeline"))return
                host.beforeDetailPaint=host.detailPaintCount
                detailTrace.points=[]
                host.phase=7
                return
            case 7:
                if(host.detailPaintCount<=host.beforeDetailPaint)return
                if(!host.check(!host.hasPixels(host.detailCanvas),"empty detail clears previous pixels"))return
                graph.combiView=false
                host.phase=8
                return
            case 8:
                const remaining=[]
                host.findCanvases(combiDetail,remaining,"processDetailTraceCanvas")
                if(!host.check(remaining.length===0,"leaving COMBI releases all four track surfaces"))return
                console.log("CPU_P4B_CANVAS_PASS")
                Qt.quit()
                return
            }
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-mini-canvas-native-") as temp:
    base = Path(temp)
    (base/"components").mkdir()
    (base/"widgets/appcontrol").mkdir(parents=True)
    shutil.copyfile(ROOT/"components/Colors.qml", base/"components/Colors.qml")
    (base/"components/qmldir").write_text("singleton Colors 1.0 Colors.qml\n")
    for name in ("ProcessMiniGraph.qml", "GraphPointTrace.qml", "GraphTracePaint.js"):
        shutil.copyfile(ROOT/"widgets/appcontrol"/name, base/"widgets/appcontrol"/name)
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
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=20)
    print(result.stdout)
    if result.returncode or "CPU_P4B_CANVAS_PASS" not in result.stdout or "CPU_P4B_CANVAS_FAIL" in result.stdout:
        raise SystemExit("Native shared mini graph rendering witness failed")
