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


# Extract the real FAVORITES model and use the original catalog policy with
# detached provider fixtures. No desktop inventory, membership store or actions.
start=source.index("    ScriptModel {\n        id: favoriteResults")
end=source.index("    function resultCount()",start)
favorite_model=source[start:end]
assert "if (!appControlWindow.menuOpen)\n                return null;" in favorite_model
assert "onPresentationCandidateChanged: publishPresentationCandidate()" in favorite_model
assert "values = presentationCandidate" in favorite_model
assert favorite_model.count("[...DesktopEntries.applications.values]")==1
favorite_model=favorite_model.replace("[...DesktopEntries.applications.values]","appControlWindow.fixtureApps")
favorite_scene=r"""
import QtQuick
import Quickshell
import "FavoritesAppControlCombiPolicy.js" as FavoriteCombi
ShellRoot {
    id: appControlWindow
    property bool menuOpen: false
    property int phase: 0
    property int hiddenEvaluations: 0
    property int hiddenPublications: 0
    property var audit: ({evaluations:0,publications:0})
    property int favoritesScopeMode: 0
    readonly property int favoritesScopeCombi: 1
    readonly property int favoritesFilterAll: -1
    property int favoritesFilterMode: -1
    readonly property int appsModeIndex: 1
    readonly property int thermalModeIndex: 2
    readonly property int systemModeIndex: 3
    readonly property int windowsModeIndex: 4
    readonly property int favoritesModeIndex: 0
    property var thermalRows: []
    property var fanRows: []
    property var systemRows: []
    property var fixtureApps: []
    property var combiStaticCatalog: []
    property var combiTaskCatalog: []
    property var taskRows: []
    QtObject { id: searchInput; property string text: "" }
    QtObject {
        id: favoriteStore
        property var favoriteDetailActionKeys: []
        property var favoriteKeys: ["task:a"]
        property var favoriteTaskMetricKeys: []
    }
    QtObject { id: windowResults; property var values: [] }
    function appEntryKey(entry) { return entry.id; }
    function isFavoriteItem(entry, mode) { return false; }
    function favoriteRecordForApp(entry) { return entry; }
    function runFavoriteDataFromKey(key) { return null; }
    function favoriteRecordForRunCommand(command,prefix) { return null; }
    function hiddenCommandRecord(command) { return null; }
    function monitorEntryHasBoxFavorite(entry,mode) { return false; }
    function favoriteRecordForModeItem(entry,mode) { return entry; }
    function taskIdentityFromFavoriteKey(key) { return key.startsWith("task:") ? key.slice(5) : ""; }
    function taskMetricFavoriteData(key) { return null; }
    function taskPersistentIdentity(entry) { audit.evaluations++; return entry.id; }
    function favoriteRecordForTaskIdentity(identity,entry) {
        return {id:identity,name:identity,_sourceModeIndex:5,
                metric:entry ? entry.metric : -1};
    }
    function favoriteEntryMatchesCopiedSubmodes(entry) { return true; }
    function check(ok,message) {
        if(!ok){console.error("CPU_P2_FAVORITES_FAIL "+message);Qt.exit(1);return false;}
        return true;
    }
    function sample(metric) {
        return [{id:"a",metric:metric},{id:"b",metric:metric+1}];
    }
"""+favorite_model+r"""
    Connections {
        target: favoriteResults
        function onValuesChanged() { appControlWindow.audit.publications++; }
    }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            switch(appControlWindow.phase){
            case 0:
                for(let i=0;i<20;i++)appControlWindow.taskRows=appControlWindow.sample(i);
                if(!appControlWindow.check(appControlWindow.audit.evaluations===0 &&
                    favoriteResults.values.length===0,"closed startup"))return;
                appControlWindow.menuOpen=true;
                break;
            case 1:
                if(!appControlWindow.check(favoriteResults.values.length===1 &&
                    favoriteResults.values[0].id==="a" &&
                    favoriteResults.values[0].metric===19,"open latest favorite"))return;
                appControlWindow.menuOpen=false;
                break;
            case 2:
                appControlWindow.hiddenEvaluations=appControlWindow.audit.evaluations;
                appControlWindow.hiddenPublications=appControlWindow.audit.publications;
                for(let i=20;i<80;i++)appControlWindow.taskRows=appControlWindow.sample(i);
                favoriteStore.favoriteKeys=["task:b"];
                searchInput.text="b";
                break;
            case 3:
                if(!appControlWindow.check(appControlWindow.audit.evaluations===appControlWindow.hiddenEvaluations &&
                    appControlWindow.audit.publications===appControlWindow.hiddenPublications,
                    "no hidden evaluation or publication"))return;
                if(!appControlWindow.check(favoriteResults.values.length===1 &&
                    favoriteResults.values[0].id==="a" &&
                    favoriteResults.values[0].metric===19 &&
                    appControlWindow.taskRows[0].metric===79,"retained view; live rows advance"))return;
                appControlWindow.menuOpen=true;
                break;
            case 4:
                if(!appControlWindow.check(favoriteResults.values.length===1 &&
                    favoriteResults.values[0].id==="b" &&
                    favoriteResults.values[0].metric===80,"reopen latest membership, query and rows"))return;
                searchInput.text="";
                appControlWindow.favoritesScopeMode=1;
                appControlWindow.combiStaticCatalog=[{id:"c",name:"cached",_sourceModeIndex:1}];
                break;
            case 5:
                if(!appControlWindow.check(favoriteResults.values.length===1 &&
                    favoriteResults.values[0].id==="c","COMBI cached catalog preserved"))return;
                appControlWindow.menuOpen=false;
                break;
            case 6:
                appControlWindow.hiddenPublications=appControlWindow.audit.publications;
                appControlWindow.combiStaticCatalog=[{id:"d",name:"new cached",_sourceModeIndex:1}];
                break;
            case 7:
                if(!appControlWindow.check(appControlWindow.audit.publications===appControlWindow.hiddenPublications &&
                    favoriteResults.values[0].id==="c","closed COMBI does not publish"))return;
                appControlWindow.menuOpen=true;
                break;
            case 8:
                if(!appControlWindow.check(favoriteResults.values.length===1 &&
                    favoriteResults.values[0].id==="d","COMBI reopen uses new cache"))return;
                console.log("CPU_P2_FAVORITES_PASS"); Qt.quit(); return;
            }
            appControlWindow.phase++;
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-favorites-native-") as tmp:
    base=Path(tmp)
    qml=base/"favorites.qml"
    qml.write_text(favorite_scene)
    (base/"FavoritesAppControlCombiPolicy.js").write_text(
        (ROOT/"services/favorites/FavoritesAppControlCombiPolicy.js").read_text())
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=12,check=False)
    print(result.stdout)
    if result.returncode or "CPU_P2_FAVORITES_PASS" not in result.stdout or "CPU_P2_FAVORITES_FAIL" in result.stdout:
        raise SystemExit("Native FAVORITES result model witness failed")
