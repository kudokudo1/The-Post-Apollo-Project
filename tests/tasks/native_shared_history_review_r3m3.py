"""Native review control plus exact requested backend recovery, isolated CI only."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskSharedAdmissionR3l3 import SharedAdmission
from test_task_shared_projection_r3l1 import local_state,store

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M3_DISPOSABLE_CI")=="1"
    qs=shutil.which("qs");assert qs
    with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as temp:
        root=Path(temp);file=root/"hierarchy-r3c2.db"
        (root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        initial=store.initialize(file,local_state());a=SharedAdmission(file)
        before=a.submit("HUB","renameTask",1,initial["digest"],{"id":"t1","title":"Edited title"})
        p=a.recovery_preview(2,before["digest"],"undoShared")
        assert p["before"]==p["after"]
        assert p["changes"]==[{"kind":"task","id":"t1","action":"change","fields":["title","updatedAtMs"],
                               "beforeLabel":"Edited title","afterLabel":"Task 1"}],p
        env=os.environ.copy()
        for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),
                        ("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
            d=root/sub;d.mkdir(mode=0o700);env[key]=str(d)
        env.update(QT_QPA_PLATFORM="xcb",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
                   WAYLAND_DISPLAY="",POST_APOLLO_R3M3_PREVIEW=json.dumps(p))
        run=subprocess.run([qs,"-p",str(ROOT/"TaskSharedHistoryReviewSmokeR3m3.qml"),"--no-color"],
                           cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=30)
        assert run.returncode==0 and "R3M3_NATIVE_PASS" in run.stdout and "R3M3_FAIL" not in run.stdout,run.stdout[-12000:]
        wires=[line.split("R3M3_REQUEST ",1)[1] for line in run.stdout.splitlines() if "R3M3_REQUEST " in line]
        assert len(wires)==1
        request=json.loads(wires[0])
        assert request=={"surface":"RECOVERY","method":"undoShared","revision":2,"digest":before["digest"],
                         "args":{"confirmed":True,"targetDigest":p["targetDigest"]}}
        assert store.read(file)==before # Native review emits intent only.
        restored=a.submit(**request)
        assert restored==store.read(file) and restored["state"]["revision"]==3
        assert restored["state"]["model"]["tasks"]==initial["state"]["model"]["tasks"]
        assert restored["state"]["origins"]==initial["state"]["origins"]
        assert not list((root/"data").rglob("apollo-hub-todo-v1.json"))
        print("R3M3_NATIVE_PASS: real review control, exact confirmation token, independent recovery readback")
if __name__=="__main__":main()
