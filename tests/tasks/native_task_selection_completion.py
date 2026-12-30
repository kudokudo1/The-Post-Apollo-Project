"""Native pointer and real durable TASKS completion: exact UI pending feedback before authority."""
import os, shutil, subprocess, sys, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchySqliteR3c2 import initialize,read
from test_task_shared_projection_r3l1 import local_state
from test_task_service_transport_r3p3a import many_projects

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1"
    with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as tmp:
        root=Path(tmp);db=root/"hierarchy-r3c2.db";(root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        old=many_projects() if os.environ.get("PA_TASK_SCALE")=="12x15" else local_state();initialize(db,old)
        env=os.environ.copy()
        for k,n in [("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache")]:
            p=root/n;p.mkdir(mode=0o700);env[k]=str(p)
        env.update(POST_APOLLO_R3M1_FIXTURE=str(db))
        fixture=ROOT/"ci-task-selection-completion.qml"
        shutil.copyfile(ROOT/"tests/fixtures/TaskSelectionCompletionNative.qml",fixture)
        try:
            proc=subprocess.run(["quickshell","--no-color","-p",str(fixture)],cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=70)
        except subprocess.TimeoutExpired as exc:
            raise AssertionError((exc.output or b"")[-30000:]) from exc
        finally:fixture.unlink(missing_ok=True)
        assert proc.returncode==0 and "TASK_SELECTION_NATIVE_PASS" in proc.stdout,(proc.returncode,proc.stdout[-32000:])
        for line in proc.stdout.splitlines():
            if "TASK_PENDING_UI_MS" in line or "TASK_AUTHORITY_READBACK_MS" in line:print(line)
        result=read(db)["state"];assert result["revision"]==4
        before={x["id"]:x for x in old["model"]["tasks"]};after={x["id"]:x for x in result["model"]["tasks"]}
        assert before.keys()==after.keys() and all(before[k]==after[k] for k in before if k!="t1")
        assert after["t1"]["done"] is not before["t1"]["done"] and after["t1"]["title"]==before["t1"]["title"]
        print("TASK_SELECTION_PERSISTENT_PASS")
if __name__=="__main__":main()
