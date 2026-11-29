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
assert "|| appControlWindow.selectedModeIndex !== appControlWindow.killModeIndex)\n                return null;" in model
assert "onPresentationCandidateChanged: publishPresentationCandidate()" in model
assert "values = presentationCandidate" in model
scene=r"""
import QtQuick
import Quickshell
ShellRoot {
    id: appControlWindow
    property bool menuOpen: false
    readonly property int killModeIndex: 7
    property int selectedModeIndex: killModeIndex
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
                appControlWindow.selectedModeIndex=1;
                appControlWindow.phase=8;return;
            }
            if(appControlWindow.phase===8){
                appControlWindow.hiddenEvaluations=appControlWindow.audit.evaluations;
                for(let i=80;i<120;i++)appControlWindow.taskRows=appControlWindow.sample(i);
                searchInput.text="alpha";
                appControlWindow.phase=9;return;
            }
            if(appControlWindow.phase===9){
                if(!appControlWindow.check(appControlWindow.audit.evaluations===appControlWindow.hiddenEvaluations &&
                    killTaskResults.values.length===1 && killTaskResults.values[0].cpu===79,
                    "open non-KILL mode freezes KILL presentation"))return;
                appControlWindow.selectedModeIndex=appControlWindow.killModeIndex;
                appControlWindow.phase=10;return;
            }
            if(appControlWindow.phase===10){
                if(!appControlWindow.check(killTaskResults.values.length===1 &&
                    killTaskResults.values[0].cpu===119,"mode reentry uses latest rows and query"))return;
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
assert "|| appControlWindow.selectedModeIndex !== appControlWindow.favoritesModeIndex)\n                return null;" in favorite_model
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
    property int selectedModeIndex: favoritesModeIndex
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
                appControlWindow.selectedModeIndex=appControlWindow.appsModeIndex;
                break;
            case 9:
                appControlWindow.hiddenPublications=appControlWindow.audit.publications;
                appControlWindow.hiddenEvaluations=appControlWindow.audit.evaluations;
                appControlWindow.favoritesScopeMode=0;
                favoriteStore.favoriteKeys=["task:a"];
                appControlWindow.taskRows=appControlWindow.sample(130);
                searchInput.text="a";
                break;
            case 10:
                if(!appControlWindow.check(appControlWindow.audit.publications===appControlWindow.hiddenPublications &&
                    appControlWindow.audit.evaluations===appControlWindow.hiddenEvaluations &&
                    favoriteResults.values.length===1 && favoriteResults.values[0].id==="d",
                    "open non-FAVORITES mode freezes projection"))return;
                appControlWindow.selectedModeIndex=appControlWindow.favoritesModeIndex;
                break;
            case 11:
                if(!appControlWindow.check(favoriteResults.values.length===1 &&
                    favoriteResults.values[0].id==="a" && favoriteResults.values[0].metric===130,
                    "mode reentry uses latest membership, query and rows"))return;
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


# Native witness for the actual COMBI scheduling and rebuild functions.
# Real timers and policy, synthetic source rows; no desktop access.
start=source.index("    property var combiStaticCatalog:")
end=source.index("    // Source filter shared",start)
catalog_state=source[start:end]
start=source.index("    function rebuildCombiStaticCatalog()")
end=source.index("    function setFavoritesScopeMode(",start)
catalog_lifecycle=source[start:end]
assert catalog_lifecycle.count("[...DesktopEntries.applications.values]")==1
catalog_lifecycle=catalog_lifecycle.replace("[...DesktopEntries.applications.values]","appControlWindow.fixtureApps")
catalog_scene=r"""
import QtQuick
import Quickshell
import "FavoritesAppControlCombiPolicy.js" as FavoriteCombi
ShellRoot {
    id: appControlWindow
    property bool menuOpen: false
    property int selectedModeIndex: 0
    readonly property int favoritesModeIndex: 0
    readonly property int favoritesScopeCombi: 1
    property int favoritesScopeMode: 1
    readonly property int runPrefixNormal: 0
    readonly property int windowsModeIndex: 2
    readonly property int thermalModeIndex: 3
    readonly property int systemModeIndex: 4
    property var fixtureApps: [{id:"app",name:"app"}]
    property var runAllCommands: []
    property var runHistory: []
    property var swayWindows: []
    property var appTabs: []
    property var thermalRows: []
    property var fanRows: []
    property var systemRows: []
    property var taskRows: []
    property var audit: ({staticReads:0,taskReads:0})
    property int phase: 0
    property int ticks: 0
    property int baselineStatic: 0
    property int baselineTask: 0
    function favoriteRecordForApp(entry) {
        audit.staticReads++;
        return {id:entry.id,name:entry.name,_sourceModeIndex:1};
    }
    function favoriteRecordForRunCommand(command,prefix) {
        return {id:command,name:command,_sourceModeIndex:2};
    }
    function favoriteRecordForModeItem(entry,mode) { return entry; }
    function taskPersistentIdentity(entry) { audit.taskReads++; return entry.id; }
    function favoriteRecordForTaskIdentity(identity,entry) {
        return {id:identity,name:identity,_sourceModeIndex:5};
    }
    function captureResultListState() { return null; }
    function restoreResultListState(state) {}
    function check(ok,message) {
        if(!ok){console.error("CPU_P2B_COMBI_FAIL "+message);Qt.exit(1);return false;}
        return true;
    }
    function advance() { phase++; ticks=0; }
    function contains(rows,id) { return rows.some(row=>row.id===id); }
"""+catalog_state+catalog_lifecycle+r"""
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            const root=appControlWindow;
            root.ticks++;
            if(root.ticks>60){root.check(false,"timeout phase "+root.phase);return;}
            switch(root.phase){
            case 0:
                root.runAllCommands=["cmd-one"];
                root.taskRows=[{id:"task-one"}];
                // Queue and cancel both timers in the same event.
                root.menuOpen=true;
                root.scheduleCombiStaticCatalogRefresh();
                root.scheduleCombiTaskCatalogRefresh();
                root.menuOpen=false;
                root.advance();return;
            case 1:
                if(root.ticks<18)return;
                if(!root.check(root.audit.staticReads===0 && root.audit.taskReads===0 &&
                    !combiStaticCatalogRefreshTimer.running && !combiTaskCatalogRefreshTimer.running &&
                    root.combiStaticCatalogDirty && root.combiTaskCatalogDirty,
                    "hidden startup and canceled work preserve dirty flags"))return;
                root.menuOpen=true;
                root.advance();return;
            case 2:
                if(root.combiStaticCatalogDirty || root.combiTaskCatalogDirty)return;
                if(!root.check(root.audit.staticReads===1 && root.audit.taskReads===1 &&
                    root.contains(root.combiStaticCatalog,"cmd-one") &&
                    root.contains(root.combiTaskCatalog,"task-one"),
                    "reopen refreshes both catalogs without another source signal"))return;
                root.baselineStatic=root.audit.staticReads;
                root.baselineTask=root.audit.taskReads;
                root.runAllCommands=["cmd-two"];
                root.taskRows=[{id:"task-two"}];
                root.selectedModeIndex=9;
                root.advance();return;
            case 3:
                if(root.ticks<18)return;
                if(!root.check(root.audit.staticReads===root.baselineStatic &&
                    root.audit.taskReads===root.baselineTask &&
                    !combiStaticCatalogRefreshTimer.running && !combiTaskCatalogRefreshTimer.running &&
                    root.combiStaticCatalogDirty && root.combiTaskCatalogDirty,
                    "leaving main mode cancels pending rebuilds"))return;
                root.selectedModeIndex=root.favoritesModeIndex;
                root.advance();return;
            case 4:
                if(root.combiStaticCatalogDirty || root.combiTaskCatalogDirty)return;
                if(!root.check(root.contains(root.combiStaticCatalog,"cmd-two") &&
                    root.contains(root.combiTaskCatalog,"task-two") &&
                    !root.contains(root.combiTaskCatalog,"task-one"),
                    "mode reentry refreshes current identity set"))return;
                root.baselineStatic=root.audit.staticReads;
                root.baselineTask=root.audit.taskReads;
                root.favoritesScopeMode=0;
                root.runAllCommands=["cmd-three"];
                root.taskRows=[{id:"task-three"}];
                root.ensureCombiCatalog();
                root.advance();return;
            case 5:
                if(root.ticks<18)return;
                if(!root.check(root.audit.staticReads===root.baselineStatic &&
                    root.audit.taskReads===root.baselineTask &&
                    !combiStaticCatalogRefreshTimer.running && !combiTaskCatalogRefreshTimer.running,
                    "ordinary favorites and explicit ensure remain inactive"))return;
                root.favoritesScopeMode=root.favoritesScopeCombi;
                root.advance();return;
            case 6:
                if(root.combiStaticCatalogDirty || root.combiTaskCatalogDirty)return;
                if(!root.check(root.contains(root.combiStaticCatalog,"cmd-three") &&
                    root.contains(root.combiTaskCatalog,"task-three"),
                    "scope reentry refreshes pending catalogs"))return;
                root.taskRows=[{id:"task-three",metric:42}];
                root.advance();return;
            case 7:
                if(root.combiTaskCatalogDirty)return;
                if(!root.check(root.contains(root.combiTaskCatalog,"task-three"),
                    "same identity clears dirty flag without replacing catalog"))return;
                console.log("CPU_P2B_COMBI_PASS"); Qt.quit(); return;
            }
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-combi-native-") as tmp:
    base=Path(tmp)
    qml=base/"combi.qml"
    qml.write_text(catalog_scene)
    (base/"FavoritesAppControlCombiPolicy.js").write_text(
        (ROOT/"services/favorites/FavoritesAppControlCombiPolicy.js").read_text())
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=15,check=False)
    print(result.stdout)
    if result.returncode or "CPU_P2B_COMBI_PASS" not in result.stdout or "CPU_P2B_COMBI_FAIL" in result.stdout:
        raise SystemExit("Native COMBI catalog lifecycle witness failed")


# Exact donor ordering routines: inactive publications do not maintain
# display slots; the retained dormant ordering routines still behave as
# before, but ordinary mode entry now explicitly refuses the retired KILL ID.
start=source.index("    function buildKillTaskOrderPositions(")
end=source.index("    // HUNTER answers two separate questions",start)
ordering=source[start:end]
assert "function onSnapshotOrdering(rows) {\n            appControlWindow.updateKillTaskOrderForSnapshot(rows);" in source
assert "updateKillTaskOrderForSnapshot(taskRows);\n                fireKillRailOnce();" in source
switch_start = source.index("    function switchMode(")
switch_end = source.index("    function ", switch_start + 10)
switch_source = source[switch_start:switch_end]
assert "if (!isNavigableMode(newModeIndex))\n            return;" in switch_source
assert "rebuildKillTaskOrderSnapshot(" not in switch_source
assert "mode !== killModeIndex;" in source
ordering_scene=r"""
import QtQuick
import Quickshell
ShellRoot {
    id: appControlWindow
    property bool menuOpen: false
    readonly property int killModeIndex: 7
    property int selectedModeIndex: killModeIndex
    readonly property int killViewNormal: 0
    readonly property int killViewHunter: 1
    property int killViewMode: killViewHunter
    property var taskRows: []
    property var killTaskOrderIds: ["known-b","known-a"]
    readonly property var killTaskOrderPositions: buildKillTaskOrderPositions(killTaskOrderIds)
    property var audit: ({eligibility:0})
    function hunterTaskActive(entry) { audit.eligibility++; return entry.cpu >= 10; }
    function hunterTaskClassVisible(entry) { return !entry.protected; }
    function hunterTaskMetricScore(entry) { return entry.cpu; }
    function check(ok,message) {
        if(!ok){console.error("CPU_P3B_ORDER_FAIL "+message);Qt.exit(1);return false;}
        return true;
    }
    function row(id,pid,cpu,protectedFlag) {
        return {id:id,pid:pid,cpu:cpu,mem:0,protected:!!protectedFlag};
    }
    function ids(expected) { return JSON.stringify(killTaskOrderIds)===JSON.stringify(expected); }
"""+ordering+r"""
    Timer {
        interval: 50; running: true; repeat: false
        onTriggered: {
            const root=appControlWindow;
            const baseline=root.audit.eligibility;
            for(let i=0;i<60;i++)
                root.updateKillTaskOrderForSnapshot([root.row("transient-"+i,500+i,90,false)]);
            if(!root.check(root.ids(["known-b","known-a"]) &&
                root.audit.eligibility===baseline,"closed snapshots skip eligibility and slot mutation"))return;
            root.menuOpen=true;
            root.selectedModeIndex=1;
            for(let i=0;i<60;i++)
                root.updateKillTaskOrderForSnapshot([root.row("other-"+i,700+i,90,false)]);
            if(!root.check(root.ids(["known-b","known-a"]) &&
                root.audit.eligibility===baseline,"other mode skips ordering"))return;
            root.taskRows=[root.row("known-a",10,90,false),root.row("known-b",20,10,false),
                root.row("new-high-pid",300,70,false),root.row("new-low-pid",100,30,false),
                root.row("protected",50,99,true),root.row("quiet",70,1,false)];
            root.selectedModeIndex=root.killModeIndex;
            // Same helper production invokes when reopening directly in KILL.
            root.updateKillTaskOrderForSnapshot(root.taskRows);
            if(!root.check(root.ids(["known-b","known-a","new-low-pid","new-high-pid"]),
                "recent reopen retains old slots and appends eligible newcomers by PID"))return;
            const visible=root.orderVisibleKillRows(root.taskRows.filter(entry=>
                root.killTaskVisibleForView(entry,root.killViewMode)),root.killTaskOrderPositions);
            if(!root.check(JSON.stringify(visible.map(entry=>entry.id))===JSON.stringify(root.killTaskOrderIds),
                "visible result order matches retained slots"))return;
            root.updateKillTaskOrderForSnapshot([root.row("known-a",10,1,false),
                root.row("known-b",20,99,false),root.row("live-new",200,15,false)]);
            if(!root.check(root.ids(["known-b","known-a","new-low-pid","new-high-pid","live-new"]),
                "visible snapshot appends without moving prior slots"))return;
            // Existing explicit mode-entry rerank still uses latest rows.
            root.rebuildKillTaskOrderSnapshot(root.killViewHunter);
            if(!root.check(root.ids(["known-a","new-high-pid","new-low-pid","known-b"]),
                "explicit entry ranking retains existing metric comparator"))return;
            console.log("CPU_P3B_ORDER_PASS"); Qt.quit();
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-order-native-") as tmp:
    base=Path(tmp)
    qml=base/"ordering.qml"
    qml.write_text(ordering_scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=12,check=False)
    print(result.stdout)
    if result.returncode or "CPU_P3B_ORDER_PASS" not in result.stdout or "CPU_P3B_ORDER_FAIL" in result.stdout:
        raise SystemExit("Native KILL ordering lifecycle witness failed")


# Extract the two real legacy delegate lookup bindings. The shared row is
# represented by its activation flag; provider lookups are counted.
def legacy_binding(anchor,prop):
    start=source.index("readonly property var "+prop+": {",source.index(anchor))
    end=source.index("\n                        }",start)
    binding=source[start:end+len("\n                        }")]
    assert "sharedKillRow.active || !appControlWindow.menuOpen" in binding
    return binding

legacy_graph=legacy_binding("id: killMiniGraphBox","sourceItem")
legacy_text=legacy_binding("id: resultNameGlowBox","liveTaskItem")
legacy_scene=r"""
import QtQuick
import Quickshell
ShellRoot {
    id: appControlWindow
    property bool menuOpen: true
    readonly property int killModeIndex: 7
    property int taskMiniHistoryRevision: 0
    property var liveRow: ({pid:10,cpu:20})
    property var audit: ({reads:0})
    property int phase: 0
    property int baseline: 0
    property var modelData: ({pid:10,cpu:1})
    function favoriteSourceItem(entry) { return entry; }
    QtObject { id: sharedKillRow; property bool active: true }
    QtObject {
        id: taskGraphController
        function liveTaskForMiniGraph(entry) {
            appControlWindow.audit.reads++;
            return appControlWindow.liveRow;
        }
    }
    QtObject {
        id: legacyGraph
        property var rowItem: appControlWindow.modelData
        property int sourceMode: appControlWindow.killModeIndex
        """+legacy_graph+r"""
    }
    QtObject {
        id: legacyText
        property var sourceItem: appControlWindow.modelData
        property int sourceMode: appControlWindow.killModeIndex
        """+legacy_text+r"""
    }
    function check(ok,message) {
        if(!ok){console.error("CPU_P4A_LEGACY_FAIL "+message);Qt.exit(1);return false;}
        return true;
    }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            switch(appControlWindow.phase){
            case 0:
                if(!appControlWindow.check(legacyGraph.sourceItem.cpu===1 &&
                    legacyText.liveTaskItem.cpu===1 && appControlWindow.audit.reads===0,
                    "shared row active: legacy fallback without lookup"))return;
                for(let i=0;i<30;i++){
                    appControlWindow.liveRow=({pid:10,cpu:30+i});
                    appControlWindow.taskMiniHistoryRevision++;
                }
                break;
            case 1:
                if(!appControlWindow.check(appControlWindow.audit.reads===0,
                    "hidden legacy bindings do not track graph revisions"))return;
                sharedKillRow.active=false;
                break;
            case 2:
                if(!appControlWindow.check(legacyGraph.sourceItem.cpu===59 &&
                    legacyText.liveTaskItem.cpu===59 &&
                    appControlWindow.audit.reads>0,"visible legacy row resumes current live lookup"))return;
                appControlWindow.menuOpen=false;
                break;
            case 3:
                if(!appControlWindow.check(legacyGraph.sourceItem.cpu===1 &&
                    legacyText.liveTaskItem.cpu===1,"closed fallback"))return;
                appControlWindow.baseline=appControlWindow.audit.reads;
                appControlWindow.liveRow=({pid:10,cpu:88});
                appControlWindow.taskMiniHistoryRevision++;
                break;
            case 4:
                if(!appControlWindow.check(appControlWindow.audit.reads===appControlWindow.baseline,
                    "closed legacy row ignores revisions"))return;
                appControlWindow.menuOpen=true;
                break;
            case 5:
                if(!appControlWindow.check(legacyGraph.sourceItem.cpu===88 &&
                    legacyText.liveTaskItem.cpu===88,"reopen legacy row resolves latest"))return;
                console.log("CPU_P4A_LEGACY_PASS"); Qt.quit(); return;
            }
            appControlWindow.phase++;
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-legacy-row-native-") as tmp:
    base=Path(tmp)
    qml=base/"legacy.qml"
    qml.write_text(legacy_scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=12,check=False)
    print(result.stdout)
    if result.returncode or "CPU_P4A_LEGACY_PASS" not in result.stdout or "CPU_P4A_LEGACY_FAIL" in result.stdout:
        raise SystemExit("Native legacy row lookup witness failed")


# Exercise the exact production Loader activation expressions with counted
# disposable stand-ins. The full mixed-mode delegate is not mounted here.
def loader_active(anchor):
    at=source.index("id: "+anchor)
    start=source.index("active:",at)+len("active:")
    end=source.index("sourceComponent:",start)
    return source[start:end].strip()

shared_active=loader_active("sharedKillRow")
legacy_active=loader_active("legacyResultRow")
mini_active=loader_active("legacyTaskMiniRenderer")
assert "selected: resultDelegate.isSelected" in source
assert "hovered: resultDelegate.isHovered" in source
assert "z: isSelected || isHovered ? 10 : 0" in source
assert "sourceComponent: ProcessMiniGraph {" in source[source.index("id: legacyTaskMiniRenderer"):]
assert "id: killMiniCpuCanvas" not in source
row_scene=r"""
import QtQuick
import Quickshell
ShellRoot {
    id: appControlWindow
    property bool menuOpen: true
    readonly property int killModeIndex: 7
    property int selectedModeIndex: killModeIndex
    property int phase: 0
    property int sharedCount: 0
    property int legacyCount: 0
    property int miniCount: 0
    Item {
        id: resultDelegate
        property var modelData: ({_taskRecord:true})
        Loader {
            id: sharedKillRow
            active: """+shared_active+r"""
            sourceComponent: Item {
                Component.onCompleted: appControlWindow.sharedCount++
                Component.onDestruction: appControlWindow.sharedCount--
            }
        }
        Loader {
            id: legacyResultRow
            active: """+legacy_active+r"""
            sourceComponent: Item {
                Component.onCompleted: appControlWindow.legacyCount++
                Component.onDestruction: appControlWindow.legacyCount--
                Item {
                    id: killMiniGraphBox
                    property bool showingTask: resultDelegate.modelData._taskRecord === true
                    Loader {
                        active: """+mini_active+r"""
                        sourceComponent: Item {
                            Component.onCompleted: appControlWindow.miniCount++
                            Component.onDestruction: appControlWindow.miniCount--
                        }
                    }
                }
            }
        }
    }
    function check(s,l,m,reason) {
        if(sharedCount===s && legacyCount===l && miniCount===m)return true;
        console.error("CPU_P4A_ROW_FAIL "+reason+" "+sharedCount+"/"+legacyCount+"/"+miniCount);
        Qt.exit(1);return false;
    }
    Timer {
        interval: 100; running:true; repeat:true
        onTriggered: {
            switch(appControlWindow.phase){
            case 0:
                if(!appControlWindow.check(1,0,0,"KILL owns the only row"))return;
                appControlWindow.selectedModeIndex=1;
                resultDelegate.modelData=({_taskRecord:false});
                break;
            case 1:
                if(!appControlWindow.check(0,1,0,"APPS has no process mini renderer"))return;
                appControlWindow.selectedModeIndex=0;
                resultDelegate.modelData=({_taskRecord:true});
                break;
            case 2:
                if(!appControlWindow.check(0,1,1,"Favorites task retains one mini renderer"))return;
                appControlWindow.menuOpen=false;
                break;
            case 3:
                if(!appControlWindow.check(0,1,0,"closed Favorites releases mini renderer"))return;
                appControlWindow.menuOpen=true;
                break;
            case 4:
                if(!appControlWindow.check(0,1,1,"reopen restores one mini renderer"))return;
                appControlWindow.selectedModeIndex=appControlWindow.killModeIndex;
                break;
            case 5:
                if(!appControlWindow.check(1,0,0,"return to KILL destroys legacy row and renderer"))return;
                console.log("CPU_P4A_ROW_PASS");Qt.quit();return;
            }
            appControlWindow.phase++;
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-exclusive-row-native-") as tmp:
    base=Path(tmp)
    qml=base/"rows.qml"
    qml.write_text(row_scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=12,check=False)
    print(result.stdout)
    if result.returncode or "CPU_P4A_ROW_PASS" not in result.stdout or "CPU_P4A_ROW_FAIL" in result.stdout:
        raise SystemExit("Native exclusive row lifecycle witness failed")


# Exact shared-row demand and host viewport expressions; synthetic visual
# objects test the binding lifecycle without mounting process actions.
row_source=(ROOT/"widgets/appcontrol/ProcessTargetRow.qml").read_text()
cpu_source=(ROOT/"widgets/cpuplus/CpuPlusKillWorkspace.qml").read_text()
def demand_expression(text,anchor):
    start=text.index("presentationActive:",text.index(anchor))
    end=text.index("selected:",start)
    return text[start+len("presentationActive:"):end].strip()
app_demand=demand_expression(source,"id: sharedKillRow")
cpu_demand=demand_expression(cpu_source,"delegate: ProcessTargetRow")
assert "readonly property bool renderActive: visible && presentationActive" in row_source
assert "showingTask: root.renderActive" in row_source
assert "historyRevision: root.renderActive ? root.controller.miniHistoryRevision : -1" in row_source
assert row_source.count("layer.enabled: root.renderActive")==4
assert "visible: root.renderActive && (root.selected || root.hovered)" in row_source
demand_scene=r"""
import QtQuick
import QtQuick.Window
import Quickshell
ShellRoot {
    id: appControlWindow
    property bool menuOpen: true
    property int phase: 0
    QtObject { id: workspace; property bool active: true }
    Window {
        visible: true
        width: 320
        height: 240
    Item { id: resultList; property real contentY: 0; height: 100 }
    Item { id: targets; property real contentY: 0; height: 100 }
    Item { id: resultDelegate; y: 50; height: 50 }
    Item {
        id: donor
        property bool presentationActive: """+app_demand+r"""
        readonly property bool renderActive: visible && presentationActive
    }
    Item {
        id: recipient
        y: resultDelegate.y
        height: resultDelegate.height
        property bool presentationActive: """+cpu_demand+r"""
        readonly property bool renderActive: visible && presentationActive
    }
    }
    function check(want,message) {
        if(donor.renderActive===want && recipient.renderActive===want)return true;
        console.error("CPU_G6A_DEMAND_FAIL "+message+" donor="+donor.renderActive+" recipient="+recipient.renderActive+" visible="+donor.visible+"/"+recipient.visible+" demand="+donor.presentationActive+"/"+recipient.presentationActive);Qt.exit(1);return false;
    }
    Timer {
        interval: 50; running: true; repeat:true
        onTriggered: {
            switch(appControlWindow.phase){
            case 0:
                if(!appControlWindow.check(true,"visible row"))return;
                resultDelegate.y=108;break;
            case 1:
                if(!appControlWindow.check(true,"12px glow margin"))return;
                resultDelegate.y=113;break;
            case 2:
                if(!appControlWindow.check(false,"offscreen bottom"))return;
                resultList.contentY=100;targets.contentY=100;break;
            case 3:
                if(!appControlWindow.check(true,"scroll into view"))return;
                resultDelegate.y=37;break;
            case 4:
                if(!appControlWindow.check(false,"offscreen top"))return;
                resultDelegate.y=45;break;
            case 5:
                if(!appControlWindow.check(true,"top edge bleed"))return;
                appControlWindow.menuOpen=false;workspace.active=false;break;
            case 6:
                if(!appControlWindow.check(false,"host closed"))return;
                appControlWindow.menuOpen=true;workspace.active=true;
                donor.visible=false;recipient.visible=false;break;
            case 7:
                if(!appControlWindow.check(false,"hidden item"))return;
                donor.visible=true;recipient.visible=true;break;
            case 8:
                if(!appControlWindow.check(true,"restore active row"))return;
                console.log("CPU_G6A_DEMAND_PASS");Qt.quit();return;
            }
            appControlWindow.phase++;
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="cpu-g6a-native-") as tmp:
    base=Path(tmp)
    qml=base/"demand.qml"
    qml.write_text(demand_scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        d=base/key;d.mkdir(mode=0o700);env[key]=str(d)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(qml),"--no-color"],cwd=base,env=env,text=True,
                          stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=12,check=False)
    print(result.stdout)
    if result.returncode or "CPU_G6A_DEMAND_PASS" not in result.stdout or "CPU_G6A_DEMAND_FAIL" in result.stdout:
        raise SystemExit("Native viewport effect demand witness failed")
