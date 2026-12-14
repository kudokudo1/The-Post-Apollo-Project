"""Native PROJECTS selection and scoped folder receipts, independent readback."""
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
        p=subprocess.run([qs,"-p",str(ROOT/"TaskSharedNativeDynamicFoldersSmokeR3m4b.qml"),"--no-color"],
                         cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=40)
        assert p.returncode==0 and "R3M4B_NATIVE_PASS" in p.stdout and "R3M4B_NATIVE_FAIL" not in p.stdout,p.stdout[-16000:]
        s=read(file)["state"]
        assert s["revision"]==s["model"]["revision"]==5
        assert [p["id"] for p in s["model"]["projects"]]==["p1"]
        assert s["model"]["nextProjectId"]==4 and s["nextBucketId"]==4
        assert all(t["projectId"]=="p1" for t in s["model"]["tasks"])
        assert [t["title"] for t in s["model"]["tasks"]]==[t["title"] for t in old["model"]["tasks"]]
        assert {b["id"]:b["projectId"] for b in s["buckets"]}=={"b1":"p1","b2":"p1","b3":"p1"}
        assert s["origins"]==old["origins"]
        assert not list((base/"data").rglob("apollo-hub-todo-v1.json"))
        print("R3M4B_NATIVE_PASS: project-bound folder edits, deferred selection isolation, transfer, deletion, independent DB readback")
if __name__=="__main__":main()
