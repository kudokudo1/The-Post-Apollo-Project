#!/usr/bin/env python3
"""Disposable native witness for the exact donor KILL result binding."""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
if os.environ.get("POST_APOLLO_MEMORY_UI_SMOKE")!="CI_DISPOSABLE_ONLY":
    raise SystemExit("Disposable CI only")
source=(ROOT/"widgets/AppControlW.qml").read_text()
start=source.index("    ScriptModel {\n        id: killTaskResults")
end=source.index("    ScriptModel {\n        id: thermalResults",start)
model=source[start:end]
assert "readonly property var presentationCandidate:" in model
assert "if (!appControlWindow.menuOpen)\n                return null;" in model
assert "onPresentationCandidateChanged: publishPresentationCandidate()" in model
assert "values = presentationCandidate" in model
scene=r"""
import QtQuick
import Quickshell
ShellRoot {
    id: appControlWindow
    property bool menuOpen: false
    property bool killTaskModelBlank: false
    property int killViewMode: 0
    readonly property int killViewHunter: 1
    property var taskRows: []
    property var killTaskOrderPositions: ({})
    property var audit: ({evaluations:0})
    property int phase: 0
    property int hiddenEvaluations: 0
    property int hiddenMetric: 0
    QtObject { id: searchInput; property string text: "" }
    function hunterTaskActive(row) { return row.cpu >= 10; }
    function hunterTaskClassVisible(row) { return !row.protected; }
    function orderVisibleKillRows(rows,positions) {
        audit.evaluations++;
        return rows.slice().sort((a,b)=>positions[a.id]-positions[b.id]);
    }
    function sample(metric) {
        return [{id:"a",pid:100,cpu:metric,comm:"alpha",args:"",user:"test"},
                {id:"b",pid:200,cpu:20,comm:"beta",args:"",user:"test",protected:true}];
    }
    function check(ok,message) {
        if(!ok){console.error("CPU_P1_DONOR_FAIL "+message);Qt.exit(1);return false;}
        return true;
    }
"""+model+r"""
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            if(appControlWindow.phase===0){
                appControlWindow.killTaskOrderPositions=({a:1,b:0});
                for(let i=0;i<20;i++)appControlWindow.taskRows=appControlWindow.sample(i);
                if(!appControlWindow.check(appControlWindow.audit.evaluations===0 &&
                    killTaskResults.values.length===0,"no startup hidden evaluation"))return;
                appControlWindow.menuOpen=true;
                appControlWindow.phase=1;return;
            }
            if(appControlWindow.phase===1){
                if(!appControlWindow.check(killTaskResults.values.length===2 &&
                    killTaskResults.values[0].id==="b" &&
                    killTaskResults.values[1].cpu===19,"opening resolves latest authoritative rows and order"))return;
                searchInput.text="alpha";
                appControlWindow.phase=2;return;
            }
            if(appControlWindow.phase===2){
                if(!appControlWindow.check(killTaskResults.values.length===1 &&
                    killTaskResults.values[0].id==="a","visible query preserved"))return;
                appControlWindow.menuOpen=false;
                appControlWindow.phase=3;return;
            }
            if(appControlWindow.phase===3){
                appControlWindow.hiddenEvaluations=appControlWindow.audit.evaluations;
                appControlWindow.hiddenMetric=killTaskResults.values[0].cpu;
                for(let i=20;i<80;i++){
                    appControlWindow.taskRows=appControlWindow.sample(i);
                    appControlWindow.killTaskOrderPositions=({a:i,b:0});
                }
                searchInput.text="";
                appControlWindow.killViewMode=1;
                appControlWindow.phase=4;return;
            }
            if(appControlWindow.phase===4){
                if(!appControlWindow.check(appControlWindow.audit.evaluations===appControlWindow.hiddenEvaluations,
                    "hidden evaluation count "+appControlWindow.audit.evaluations+" expected "+appControlWindow.hiddenEvaluations))return;
                if(!appControlWindow.check(killTaskResults.values.length===1,
                    "hidden presentation row count "+killTaskResults.values.length+" expected 1"))return;
                if(!appControlWindow.check(killTaskResults.values[0].cpu===appControlWindow.hiddenMetric,
                    "hidden presentation metric "+killTaskResults.values[0].cpu+" expected "+appControlWindow.hiddenMetric))return;
                if(!appControlWindow.check(appControlWindow.taskRows[0].cpu===79,
                    "authoritative rows advance while hidden"))return;
                appControlWindow.menuOpen=true;
                appControlWindow.phase=5;return;
            }
            if(appControlWindow.phase===5){
                if(!appControlWindow.check(killTaskResults.values.length===1 &&
                    killTaskResults.values[0].id==="a" && killTaskResults.values[0].cpu===79,
                    "reopen uses current Hunter filters and latest rows"))return;
                appControlWindow.killTaskModelBlank=true;
                appControlWindow.phase=6;return;
            }
            if(appControlWindow.phase===6){
                if(!appControlWindow.check(killTaskResults.values.length===0,"existing transition blank guard"))return;
                appControlWindow.killTaskModelBlank=false;
                appControlWindow.phase=7;return;
            }
            if(appControlWindow.phase===7){
                if(!appControlWindow.check(killTaskResults.values.length===1 &&
                    killTaskResults.values[0].cpu===79,"transition restored"))return;
                console.log("CPU_P1_DONOR_PASS");
                Qt.quit();
            }
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-donor-native-") as tmp:
    base=Path(tmp);qml=base/"smoke.qml";qml.write_text(scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=12,check=False)
    print(result.stdout)
    if result.returncode or "CPU_P1_DONOR_PASS" not in result.stdout or "CPU_P1_DONOR_FAIL" in result.stdout:
        raise SystemExit("Native donor result binding witness failed")
