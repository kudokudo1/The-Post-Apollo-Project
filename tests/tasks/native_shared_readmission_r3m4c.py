"""Actual shared writer child death and explicit fresh-session admission."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchySqliteR3c2 import initialize,read
from TaskHierarchySourceBackupR3c3 import write_new
from test_task_shared_projection_r3l1 import local_state

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1"
    assert os.environ.get("POST_APOLLO_R3M4C_FAULT_CI")=="1"
    qs=shutil.which("qs");assert qs
    for phase in ("before_commit","after_commit"):
        with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as temp:
            base=Path(temp);file=base/"hierarchy-r3c2.db"
            write_new(base/"R3L3_TEST_ONLY",b"R3L3_SYNTHETIC_ONLY\n")
            old=local_state();initialize(file,old)
            env=os.environ.copy()
            for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),
                            ("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
                target=base/sub;target.mkdir(mode=0o700);env[key]=str(target)
            env.update(QT_QPA_PLATFORM="xcb",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
                       WAYLAND_DISPLAY="",POST_APOLLO_R3M1_FIXTURE=str(file),POST_APOLLO_R3M4C_PHASE=phase)
            p=subprocess.run([qs,"-p",str(ROOT/"TaskSharedNativeReadmissionSmokeR3m4c.qml"),"--no-color"],
                             cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=40)
            if p.returncode!=0 or "R3M4C_NATIVE_PASS" not in p.stdout or "R3M4C_NATIVE_FAIL" in p.stdout:
                # Record independently observed synthetic DB metadata before
                # cleanup. Never mask a native failure with this readback.
                from TaskHierarchyBackupR3n1 import observe
                try:
                    s=observe(file)
                    print("R3M4C_FAILURE_DB",phase,"revision",s["result"]["state"]["revision"],
                          "undo",len(s["history"]["undo"]),"redo",len(s["history"]["redo"]),flush=True)
                except Exception as e:
                    print("R3M4C_FAILURE_DB",phase,type(e).__name__,flush=True)
                raise AssertionError(p.stdout[-16000:])
            s=read(file)["state"];committed=phase=="after_commit"
            assert s["revision"]==s["model"]["revision"]==(3 if committed else 2)
            tasks={t["id"]:t for t in s["model"]["tasks"]}
            assert tasks["t1"]["done"] is committed and tasks["t5"]["title"]=="New explicit edit"
            assert len(tasks)==4 and s["origins"]==old["origins"]
            assert not list((base/"data").rglob("apollo-hub-todo-v1.json"))
            print("R3M4C_NATIVE_PASS:",phase,"child loss, read-only review, explicit fresh session, no replay")
if __name__=="__main__":main()
