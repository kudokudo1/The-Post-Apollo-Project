#!/usr/bin/env python3
"""Matched disposable renderer comparison; never launch the real desktop shell."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
RENDERER = "widgets/appcontrol/ProcessMiniGraph.qml"
BASELINE = "45460a907fa1ac2959e89b2bbe3926e605ad8fd7"
CANDIDATE = "1802b507cdb1ff178b80afe4fc444b33ae5425a8"
ROWS = 12
UPDATES = 6
SCENE = r"""
import QtQuick
import QtQuick.Window
import Quickshell
import "widgets/appcontrol" as Graphs
import "services/system" as System
ShellRoot {
    id: host
    readonly property bool combined: __COMBI__
    readonly property int rowCount: __ROWS__
    property int revision: 0
    property var samples: frame(0)
    property bool measuring: false
    property double startedAt: 0
    property double previousTick: 0
    property double maxGap: 0
    property int ticks: 0
    property var frameIntervals: []
    property double previousFrame: 0
    property double publishTotal: 0
    property double publishMax: 0
    function frame(sequence) {
        const next=[]
        for (let row=0;row<rowCount;row++) {
            const values=[]
            for (let i=0;i<48;i++)
                values.push(2.5+2*Math.sin((i+sequence+row*3)*0.17))
            next.push(values)
        }
        return next
    }
    function countItems(item) {
        let n=1
        for (const child of item.children || []) n+=countItems(child)
        return n
    }
    System.GraphHistory { id: graphGeometry }
    Window {
        id: benchWindow
        visible: true
        width: 360
        height: 220
        color: "#16051f"
        onFrameSwapped: {
            if (!host.measuring) return
            const now=Date.now()
            if (host.previousFrame>0)
                host.frameIntervals.push(now-host.previousFrame)
            host.previousFrame=now
        }
        Grid {
            id: board
            anchors.centerIn: parent
            columns: 4
            spacing: 6
            Repeater {
                model: host.rowCount
                delegate: Graphs.ProcessMiniGraph {
                    id: graph
                    required property int index
                    width: 82
                    height: 40
                    geometry: graphGeometry
                    taskIdentity: "synthetic-"+index
                    historyRevision: host.revision
                    historyLimit: 48
                    scrollDuration: 1080
                    combiView: host.combined
                    metricKey: host.combined ? "combined" : "normal"
                    readHistory: function() { return host.samples[index] }
                    readMetricHistory: function(key) {
                        return host.samples[index].map(v=>v*(key==="cpu"?1:key==="mem"?2:key==="io"?0.1:0.25))
                    }
                    metricRange: function(key) { return key==="io"?0.25:5 }
                }
            }
        }
    }
    Timer {
        interval: 2000
        running: true
        repeat: false
        onTriggered: {
            host.measuring=true
            host.startedAt=Date.now()
            host.previousTick=host.startedAt
            console.log("BENCH_BEGIN")
            updateTimer.start()
            tickTimer.start()
        }
    }
    Timer {
        id: tickTimer
        interval: 50
        repeat: true
        onTriggered: {
            const now=Date.now()
            host.maxGap=Math.max(host.maxGap,now-host.previousTick)
            host.previousTick=now
            host.ticks++
        }
    }
    Timer {
        id: updateTimer
        interval: 1200
        repeat: true
        onTriggered: {
            if (host.revision===__UPDATES__) {
                host.measuring=false
                tickTimer.stop()
                stop()
                console.log("BENCH_RESULT "+JSON.stringify({
                    mode:host.combined?"combi":"normal",rows:host.rowCount,
                    updates:host.revision,elapsedMs:Date.now()-host.startedAt,
                    itemCount:host.countItems(board),ticks:host.ticks,
                    maxEventLoopIntervalMs:host.maxGap,
                    frameIntervalsMs:host.frameIntervals,
                    publishTotalMs:host.publishTotal,publishMaxMs:host.publishMax
                }))
                Qt.quit()
                return
            }
            const next=host.frame(host.revision+1)
            const t=Date.now()
            host.samples=next
            host.revision++
            const elapsed=Date.now()-t
            host.publishTotal+=elapsed
            host.publishMax=Math.max(host.publishMax,elapsed)
        }
    }
}
"""

def git_file(ref, path):
    return subprocess.check_output(["git","show",f"{ref}:{path}"],cwd=ROOT)

def resolve(ref):
    if not re.fullmatch(r"[0-9a-f]{40}",ref):
        raise ValueError("Use exact full commit SHA")
    return subprocess.check_output(["git","rev-parse",f"{ref}^{{commit}}"],cwd=ROOT,text=True).strip()

def process_sample(pid):
    try:
        stat=Path(f"/proc/{pid}/stat").read_text()
        fields=stat[stat.rfind(")")+2:].split()
        ticks=int(fields[11])+int(fields[12])
        status=Path(f"/proc/{pid}/status").read_text()
        rss=int(re.search(r"^VmRSS:\s+(\d+)",status,re.M).group(1))
        return (ticks,rss)
    except (OSError,ValueError,AttributeError,IndexError):
        return None

def bench(ref, mode, trial, geometry_ref):
    with tempfile.TemporaryDirectory(prefix="post-apollo-g1-renderer-") as temp:
        base=Path(temp)
        for path,source in (
            (RENDERER,ref),
            ("components/Colors.qml",geometry_ref),
            ("services/system/GraphHistory.qml",geometry_ref),
        ):
            target=base/path
            target.parent.mkdir(parents=True,exist_ok=True)
            target.write_bytes(git_file(source,path))
        (base/"components/qmldir").write_text("singleton Colors 1.0 Colors.qml\n")
        qml=base/"smoke.qml"
        qml.write_text(SCENE.replace("__COMBI__","true" if mode=="combi" else "false")
                       .replace("__ROWS__",str(ROWS)).replace("__UPDATES__",str(UPDATES)))
        env=os.environ.copy()
        for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
            directory=base/key
            directory.mkdir(mode=0o700)
            env[key]=str(directory)
        env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",
                   WAYLAND_DISPLAY="",DISPLAY="",POST_APOLLO_ARRAY_COPY_PROBE="0")
        samples=[]
        log=base/"run.log"
        with log.open("w") as out:
            p=subprocess.Popen(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,
                               stdout=out,stderr=subprocess.STDOUT)
            t0=time.monotonic()
            try:
                while p.poll() is None:
                    if time.monotonic()-t0>35:
                        raise TimeoutError("Renderer comparison timed out")
                    data=process_sample(p.pid)
                    # Only include samples while the QML measurement window is
                    # active; the log marker is observational, not synchronized.
                    if data is not None and "BENCH_BEGIN" in log.read_text(errors="replace") and "BENCH_RESULT" not in log.read_text(errors="replace"):
                        samples.append((time.monotonic(),*data))
                    time.sleep(0.2)
            finally:
                if p.poll() is None:
                    p.kill()
                p.wait()
        output=log.read_text(errors="replace")
        lines=[line.split("BENCH_RESULT ",1)[1] for line in output.splitlines() if "BENCH_RESULT " in line]
        if p.returncode or len(lines)!=1 or len(samples)<2:
            raise RuntimeError(output[-12000:])
        result=json.loads(lines[0])
        if result["updates"]!=UPDATES or result["rows"]!=ROWS:
            raise RuntimeError("Incomplete workload")
        first,last=samples[0],samples[-1]
        result.update(commit=ref,trial=trial,backend="Qt Quick software / offscreen",
                      cpuPct=(last[1]-first[1])/os.sysconf("SC_CLK_TCK")/(last[0]-first[0])*100,
                      sampledPeakRssKiB=max(s[2] for s in samples),resourceObservedMs=(last[0]-first[0])*1000,
                      frameIntervalsObserved=len(result["frameIntervalsMs"]))
        intervals=sorted(result.pop("frameIntervalsMs"))
        result["frameIntervalP95Ms"]=intervals[int((len(intervals)-1)*0.95)] if intervals else None
        print(json.dumps(result,sort_keys=True),flush=True)
        return result

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--baseline",default=BASELINE)
    parser.add_argument("--candidate",default=CANDIDATE)
    args=parser.parse_args()
    if os.environ.get("POST_APOLLO_MEMORY_UI_SMOKE")!="CI_DISPOSABLE_ONLY":
        raise SystemExit("Disposable CI only")
    baseline,candidate=resolve(args.baseline),resolve(args.candidate)
    results=[]
    # Reverse order on second repetition to reduce warm-host/order bias.
    for trial in (1,2):
        for mode in ("normal","combi"):
            for ref in ((baseline,candidate) if trial==1 else (candidate,baseline)):
                results.append(bench(ref,mode,trial,baseline))
    print("G1_RENDERER_COMPARISON "+json.dumps(results,sort_keys=True),flush=True)

if __name__=="__main__":
    main()
