"""CI-only real Quickshell process smoke, not a user launcher."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchySqliteR3c2 import initialize,read
from test_task_hierarchy_sqlite_r3c2 import baseline

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3K_DISPOSABLE_CI")=="1","CI_ONLY"
    qs=shutil.which("qs")
    assert qs,"REAL_QUICKSHELL_REQUIRED"
    with tempfile.TemporaryDirectory(prefix="tasks-r3k-") as temp:
        base=Path(temp)
        file=base/"hierarchy-r3c2.db"
        (base/"R3K_TEST_ONLY").write_bytes(b"R3K_SYNTHETIC_ONLY\n")
        old=baseline()
        initialize(file,old)
        env=os.environ.copy()
        for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
            target=base/sub;target.mkdir(mode=0o700);env[key]=str(target)
        env.update(QT_QPA_PLATFORM="xcb",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",WAYLAND_DISPLAY="",POST_APOLLO_R3K_FIXTURE=str(file))
        proc=subprocess.run([qs,"-p",str(ROOT/"TaskProjectNativeSmokeR3k.qml"),"--no-color"],cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=30)
        assert proc.returncode==0 and "R3K_NATIVE_PASS" in proc.stdout and "R3K_NATIVE_FAIL" not in proc.stdout,proc.stdout[-6000:]
        new=read(file)["state"]
        assert new["revision"]==5
        assert next(p for p in new["placements"] if p["id"]=="t1")["parentId"]=="b3"
        assert new["origins"]==old["origins"]
        assert new["model"]["operations"]==old["model"]["operations"]
        assert new["model"]["tasks"]==old["model"]["tasks"]
        assert new["model"]["projects"]==old["model"]["projects"]
        print("R3K_NATIVE_PASS: real Quickshell, process transport, independent database readback")
if __name__=="__main__":main()
