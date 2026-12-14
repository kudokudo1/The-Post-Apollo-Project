"""Actual Notes handler and native history control use one shared fixture process."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchySqliteR3c2 import initialize,read
from test_task_shared_projection_r3l1 import local_state

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1"
    qs=shutil.which("qs");assert qs
    with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as temp:
        base=Path(temp);file=base/"hierarchy-r3c2.db"
        (base/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        old=local_state();initialize(file,old)
        env=os.environ.copy()
        for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),
                        ("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
            target=base/sub;target.mkdir(mode=0o700);env[key]=str(target)
        env.update(QT_QPA_PLATFORM="xcb",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
                   WAYLAND_DISPLAY="",POST_APOLLO_R3M1_FIXTURE=str(file))
        proc=subprocess.run([qs,"-p",str(ROOT/"TaskSharedNativeRecoverySmokeR3m3b.qml"),"--no-color"],
                            cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=40)
        assert proc.returncode==0 and "R3M3B_NATIVE_PASS" in proc.stdout and "R3M3B_NATIVE_FAIL" not in proc.stdout,proc.stdout[-16000:]
        s=read(file)["state"]
        assert s["revision"]==s["model"]["revision"]==5
        assert s["model"]["tasks"][:3]==old["model"]["tasks"]
        t={row["id"]:row for row in s["model"]["tasks"]}
        assert t["t5"]["title"]==t["t6"]["title"]=="Native imported task"
        assert t["t5"]["done"] is False and t["t6"]["done"] is True
        assert t["t7"]["title"]=="Competing native task"
        assert s["origins"]==old["origins"]+[
            {"taskId":"t5","noteId":"n2","title":"Native imported task","occurrence":1},
            {"taskId":"t6","noteId":"n2","title":"Native imported task","occurrence":2}]
        assert s["buckets"]==old["buckets"]
        assert not list((base/"data").rglob("apollo-hub-todo-v1.json"))
        print("R3M3B_NATIVE_PASS: real Notes transfer handler, native review, undo/redo, stale confirmation refused, independent readback")
if __name__=="__main__":main()
