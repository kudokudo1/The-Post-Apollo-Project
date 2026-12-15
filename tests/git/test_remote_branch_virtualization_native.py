#!/usr/bin/env python3
"""Run exact production remote branch ListView with synthetic data and stub controls.
Tests real Qt ListView allocation/scrolling and action wiring, not full GitW or memory.
Never opens a repository or performs Git operations.
"""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_REMOTE_BRANCH_SMOKE") == "CI_DISPOSABLE_ONLY"
source = (ROOT / "widgets/GitRepositoryView.qml").read_text()
start = source.index("ListView {\n                            id: repositoryScroll2")
end = source.index("NeonScrollBar {", start)
# Production list body up to scrollbar; complete it with its closing brace.
body = source[start:end] + "\n}"
# Exact production filtering and confirmation functions.
functions = source[source.index("    function remoteBranchRows()"):source.index("    function projectLines()")]
scene = """
import QtQuick
import QtQuick.Window
import Quickshell
ShellRoot {
    Window {
        id: root
        width: 900; height: 760; visible: true
        property string selectedRemoteName: ""
        property string selectedRemoteBranch: ""
        property string armedAction: ""
        property int phase: 0
        property int ticks: 0
        property var calls: []
        property var repositoryService: QtObject {
            property bool actionBusy: false
            property var remoteBranches: {
                const result = [];
                for (let i=0; i<4000; i++) {
                    const remote = i<2000 ? "origin" : "upstream";
                    result.push({remote:remote, name:remote+"/feature/"+i,
                                 shortSha:"abc123", epoch:0});
                }
                return result;
            }
            function deleteRemoteBranch(remote, branch, confirmed) {
                root.calls = root.calls.concat([{remote:remote,branch:branch,confirmed:confirmed}]);
            }
        }
        QtObject {
            id: Colors
            property color dark: "#222222"
            property color orange: "orange"
            property color white: "white"
            property color red: "red"
        }
        component GohuText: Text {}
        component MiniButton: Rectangle {
            property string label: ""
            property color accent: "red"
            property bool enabledAction: true
            signal triggered()
        }
        function ageLabel(epoch) { return "fixture"; }
        function require(ok, message) {
            if (!ok) {
                console.error("GIT_REMOTE_BRANCH_FAIL // "+message);
                Qt.exit(1);
            }
            return ok;
        }
        function liveRows() {
            let count=0;
            for (let i=0; i<repositoryScroll2.count; i++)
                if (repositoryScroll2.itemAtIndex(i)) count++;
            return count;
        }
        function button(row) {
            return row.children.find(child => child.label !== undefined);
        }
""" + functions + body + """
        Timer {
            interval: 100; running: true; repeat: true
            onTriggered: {
                if (++root.ticks > 100) { root.require(false,"timeout"); return; }
                const list=repositoryScroll2;
                if (root.phase===0) {
                    if (!list.itemAtIndex(0)) return;
                    if (!root.require(list.count===4000,"complete inventory")) return;
                    const count=root.liveRows();
                    if (!root.require(count>0 && count<100,"bounded initial delegates: "+count)) return;
                    console.log("REMOTE_BRANCH_INITIAL_DELEGATES="+count);
                    list.positionViewAtEnd();
                    root.phase=1;
                } else if (root.phase===1) {
                    const row=list.itemAtIndex(3999);
                    if (!row) return;
                    if (!root.require(root.liveRows()<100,"bounded end delegates")) return;
                    if (!root.require(row.modelData.name==="upstream/feature/3999","exact end identity")) return;
                    const action=root.button(row);
                    if (!root.require(action && action.label==="DELETE","action present")) return;
                    action.triggered();
                    if (!root.require(root.calls.length===0 && action.label==="CONFIRM","first action arms only")) return;
                    action.triggered();
                    const call=root.calls[0];
                    if (!root.require(root.calls.length===1 && call.remote==="upstream" && call.branch==="feature/3999" && call.confirmed===true,"exact synthetic dispatch")) return;
                    root.selectedRemoteName="origin";
                    list.positionViewAtBeginning();
                    root.phase=2;
                } else if (root.phase===2) {
                    const row=list.itemAtIndex(0);
                    if (!row || list.count!==2000) return;
                    if (!root.require(row.modelData.name==="origin/feature/0" && root.liveRows()<100,"filtered inventory and bounded delegates")) return;
                    root.selectedRemoteBranch=row.modelData.name;
                    if (!root.require(row.border.width===1,"identity selection")) return;
                    root.repositoryService.remoteBranches=[];
                    root.phase=3;
                } else {
                    if (!root.require(list.count===0,"empty inventory")) return;
                    console.log("GIT_REMOTE_BRANCH_PASS");
                    Qt.exit(0);
                }
            }
        }
    }
}
"""
# QML ids start lowercase; substitute the fixture's local palette only.
scene = scene.replace("id: Colors", "id: fixtureColors").replace("Colors.", "fixtureColors.")
with tempfile.TemporaryDirectory(prefix="git-remote-branch-") as tmp:
    base=Path(tmp)
    path=base/"smoke.qml"
    path.write_text(scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory=base/key
        directory.mkdir(mode=0o700)
        env[key]=str(directory)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
               QS_DISABLE_FILE_WATCHER="1",WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(path),"--no-color"],cwd=base,env=env,
                          text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=25)
    print(result.stdout)
    assert result.returncode==0 and "GIT_REMOTE_BRANCH_PASS" in result.stdout
    assert not any(marker in result.stdout for marker in ("GIT_REMOTE_BRANCH_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))
