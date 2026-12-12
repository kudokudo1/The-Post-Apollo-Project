"""CI-only native shared consumer rehearsal, with independent DB verification."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from test_task_shared_projection_r3l1 import local_state
from TaskHierarchySqliteR3c2 import initialize,read

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true"
    assert os.environ.get("POST_APOLLO_R3K_DISPOSABLE_CI")=="1"
    qs=shutil.which("qs")
    assert qs,"REAL_QUICKSHELL_REQUIRED"
    with tempfile.TemporaryDirectory(prefix="tasks-r3k-") as temp:
        base=Path(temp)
        file=base/"hierarchy-r3c2.db"
        (base/"R3K_TEST_ONLY").write_bytes(b"R3K_SYNTHETIC_ONLY\n")
        old=local_state()
        initialize(file,old)
        env=os.environ.copy()
        for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),
                        ("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
            target=base/sub
            target.mkdir(mode=0o700)
            env[key]=str(target)
        env.update(QT_QPA_PLATFORM="xcb",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
                   WAYLAND_DISPLAY="",POST_APOLLO_R3K_FIXTURE=str(file))
        proc=subprocess.run([qs,"-p",str(ROOT/"TaskSharedNativeSmokeR3l2.qml"),"--no-color"],
                            cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=35)
        assert proc.returncode==0 and "R3L2_NATIVE_PASS" in proc.stdout and "R3L2_NATIVE_FAIL" not in proc.stdout,proc.stdout[-10000:]
        new=read(file)["state"]
        assert new["revision"]==new["model"]["revision"]==3
        t=next(t for t in new["model"]["tasks"] if t["id"]=="t1")
        assert t["title"]=="Native shared title" and t["done"] is True
        assert new["origins"]==old["origins"] and new["placements"]==old["placements"]
        assert new["model"]["projects"]==old["model"]["projects"]
        assert not list((base/"data").rglob("apollo-hub-todo-v1.json"))
        print("R3L2_NATIVE_PASS: real consumer components, one candidate revision, independent SQLite readback")
if __name__=="__main__":main()
