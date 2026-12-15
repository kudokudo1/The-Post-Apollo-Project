#!/usr/bin/env python3
"""Disposable native Qt test of the production changed-file ListView.
No real Git repository, no Git operations, and no full-shell memory claim.
"""
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_CHANGED_FILE_SMOKE") == "CI_DISPOSABLE_ONLY"
source = (ROOT / "widgets/GitChangesView.qml").read_text()
start = source.index("ListView {\n                            id: changesScroll1")
end = source.index("NeonScrollBar {", start)
body = source[start:end] + "\n}"
scene = """
import QtQuick
import QtQuick.Window
import Quickshell
ShellRoot {
    Window {
        id: root
        width: 800; height: 640; visible: true
        property string selectedPath: ""
        property int phase: 0
        property int ticks: 0
        property var calls: []
        property var changesService: QtObject {
            property var files: {
                const result = [];
                for (let i=0; i<4000; i++)
                    result.push({path:"src/file-"+i+".qml", label:"MODIFIED",
                        indexStatus:"M", worktreeStatus:" ", staged:true,
                        conflict:false, untracked:false, originalPath:""});
                return result;
            }
            readonly property int changedCount: files.length
        }
        QtObject {
            id: fixtureColors
            property color black: "#111111"
            property color white: "#ffffff"
            property color red: "#ff0000"
            property color green: "#00ff00"
            property color magenta: "#ff00ff"
            property color orange: "#ffa500"
        }
        component GohuText: Text {}
        function selectFile(row) {
            calls = calls.concat([row.path]);
            selectedPath = row.path;
        }
        function require(ok, message) {
            if (!ok) {
                console.error("GIT_CHANGED_FILE_FAIL // " + message);
                Qt.exit(1);
            }
            return ok;
        }
        function liveRows() {
            let count=0;
            for (let i=0; i<changesScroll1.count; i++)
                if (changesScroll1.itemAtIndex(i)) count++;
            return count;
        }
""" + body.replace("Colors.", "fixtureColors.") + """
        Timer {
            interval: 100; running: true; repeat: true
            onTriggered: {
                if (++root.ticks > 100) { root.require(false,"timeout phase "+root.phase); return; }
                const list=changesScroll1;
                if (root.phase===0) {
                    if (!list.itemAtIndex(0) || !list.headerItem) return;
                    if (!root.require(list.count===4000,"full inventory")) return;
                    if (!root.require(!list.headerItem.visible && list.headerItem.height===0,"nonempty header hidden")) return;
                    const count=root.liveRows();
                    if (!root.require(count>0 && count<100,"bounded initial delegates: "+count)) return;
                    console.log("CHANGED_FILE_INITIAL_DELEGATES="+count);
                    list.positionViewAtEnd();
                    root.phase=1;
                } else if (root.phase===1) {
                    const row=list.itemAtIndex(3999);
                    if (!row) return;
                    if (!root.require(root.liveRows()<100,"bounded end delegates")) return;
                    if (!root.require(row.modelData.path==="src/file-3999.qml","last file identity")) return;
                    const area=row.children.find(child => typeof child.clicked==="function");
                    if (!root.require(!!area,"selection control present")) return;
                    area.clicked(null);
                    if (!root.require(root.calls.length===1 && root.calls[0]==="src/file-3999.qml","exact selectFile handoff")) return;
                    if (!root.require(root.selectedPath==="src/file-3999.qml" && row.border.width===1,"selection follows identity")) return;
                    root.changesService.files=[{path:"src/renamed.qml",label:"RENAMED",originalPath:"src/old.qml",indexStatus:"R",worktreeStatus:" ",staged:true}];
                    list.positionViewAtBeginning();
                    root.phase=2;
                } else if (root.phase===2) {
                    const row=list.itemAtIndex(0);
                    if (!row || list.count!==1) return;
                    if (!root.require(row.modelData.path==="src/renamed.qml" && row.border.width===0,"refresh replaces old selection presentation")) return;
                    root.changesService.files=[];
                    root.phase=3;
                } else {
                    if (!root.require(list.count===0 && list.headerItem.visible && list.headerItem.height>0,"clean worktree header")) return;
                    console.log("GIT_CHANGED_FILE_PASS");
                    Qt.exit(0);
                }
            }
        }
    }
}
"""
with tempfile.TemporaryDirectory(prefix="git-changed-file-") as tmp:
    base=Path(tmp)
    path=base/"smoke.qml"
    path.write_text(scene)
    env=os.environ.copy()
    for key in ("HOME","XDG_CACHE_HOME","XDG_CONFIG_HOME","XDG_STATE_HOME","XDG_DATA_HOME","XDG_RUNTIME_DIR"):
        directory=base/key
        directory.mkdir(mode=0o700)
        env[key]=str(directory)
    env.update(QT_QPA_PLATFORM="offscreen",QT_QUICK_BACKEND="software",
               LIBGL_ALWAYS_SOFTWARE="1",QS_DISABLE_FILE_WATCHER="1",
               WAYLAND_DISPLAY="",DISPLAY="")
    result=subprocess.run(["qs","-p",str(path),"--no-color"],cwd=base,env=env,
                          text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=25)
    print(result.stdout)
    assert result.returncode==0 and "GIT_CHANGED_FILE_PASS" in result.stdout
    assert not any(marker in result.stdout for marker in ("GIT_CHANGED_FILE_FAIL","TypeError:","ReferenceError:","Binding loop detected","Unable to assign"))
