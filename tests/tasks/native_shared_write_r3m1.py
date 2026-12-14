"""Native mixed-surface write rehearsal with independent final readback."""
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
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1","CI_ONLY"
    qs=shutil.which("qs")
    assert qs,"REAL_QUICKSHELL_REQUIRED"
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
        proc=subprocess.run([qs,"-p",str(ROOT/"TaskSharedNativeWriteSmokeR3m1.qml"),"--no-color"],
                            cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=35)
        assert proc.returncode==0 and "R3M1_NATIVE_PASS" in proc.stdout and "R3M1_NATIVE_FAIL" not in proc.stdout,proc.stdout[-12000:]
        new=read(file)["state"]
        assert new["revision"]==new["model"]["revision"]==7
        t=next(t for t in new["model"]["tasks"] if t["id"]=="t5")
        assert t["title"]=="Native shared root" and t["projectId"]=="p1" and t["dueDate"]=="2026-12-12" and t["done"] is True
        assert new["model"]["tasks"][:3]==old["model"]["tasks"]
        assert next(p for p in new["placements"] if p["id"]=="t5")["parentId"]=="b2"
        assert next(t for t in new["model"]["tasks"] if t["id"]=="t6")["title"]=="Native imported task"
        assert new["origins"]==old["origins"]+[{"taskId":"t6","noteId":"n2","title":"Native imported task","occurrence":1}]
        assert not list((base/"data").rglob("apollo-hub-todo-v1.json"))
        print("R3M1_NATIVE_PASS: real consumer save handlers, folder move, Notes adapter, one process, independent DB readback, failure locked")
if __name__=="__main__":main()
