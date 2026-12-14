"""Native actual TASKS controls through the dedicated reviewed service process."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"tests/tasks/fixtures"))
from TaskHierarchyHandoffR3n2 import Handoff
from TaskHierarchySourceBackupR3c3 import write_new,read_bytes,legacy_projection
from TaskHierarchyBackupR3n1 import MARKER,observe
from TaskInterruptedWriteReviewR3m4a import identity
from test_task_shared_projection_r3l1 import local_state

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1"
    qs=shutil.which("qs");assert qs
    with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as temp:
        root=Path(temp);db=root/"hierarchy-r3c2.db"
        raw=json.dumps(legacy_projection(local_state()),ensure_ascii=False).encode("utf-8")
        write_new(root/"R3L3_TEST_ONLY",MARKER)
        write_new(root/"legacy-fixture.json",raw)
        handoff=Handoff(root,"native-cutover-owner",bootstrap=True)
        try:
            handoff.freeze();prepared=handoff.prepare();handoff.activate(prepared,True)
        finally:handoff.close()
        before=observe(db)
        assert before["result"]["state"]["revision"]==0
        review={"sourceDigest":prepared["sourceDigest"],"identity":prepared["identity"],"confirmed":True}
        env=os.environ.copy()
        for key,sub in (("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),
                        ("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache"),("XDG_RUNTIME_DIR","runtime")):
            target=root/sub;target.mkdir(mode=0o700);env[key]=str(target)
        env.update(QT_QPA_PLATFORM="xcb",QT_QUICK_BACKEND="software",LIBGL_ALWAYS_SOFTWARE="1",
                   WAYLAND_DISPLAY="",POST_APOLLO_R3M1_FIXTURE=str(db),POST_APOLLO_R3P3B_DISPOSABLE_CI="1",
                   POST_APOLLO_R3P4_OWNED_REVIEW=json.dumps(review))
        proc=subprocess.run([qs,"-p",str(ROOT/"TaskSharedNativeRecoverySmokeR3m3b.qml"),"--no-color"],
                            cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=40)
        assert proc.returncode==0 and "R3P4_NATIVE_OWNED_PASS" in proc.stdout and "R3M3B_NATIVE_FAIL" not in proc.stdout,proc.stdout[-16000:]
        after=observe(db);s=after["result"]["state"]
        assert s["revision"]==s["model"]["revision"]==5
        old=before["result"]["state"]
        assert s["model"]["tasks"][:3]==old["model"]["tasks"]
        tasks={t["id"]:t for t in s["model"]["tasks"]}
        assert tasks["t5"]["title"]==tasks["t6"]["title"]=="Native imported task"
        assert tasks["t5"]["done"] is False and tasks["t6"]["done"] is True
        assert tasks["t7"]["title"]=="Competing native task"
        assert s["origins"]==old["origins"]+[
            {"taskId":"t5","noteId":"n2","title":"Native imported task","occurrence":1},
            {"taskId":"t6","noteId":"n2","title":"Native imported task","occurrence":2}]
        assert len(s["buckets"])==1 and s["buckets"][0]["title"]=="Owned native folder"
        assert s["buckets"][0]["projectId"]=="p1"
        assert read_bytes(root/"legacy-fixture.json")==raw==read_bytes(root/"legacy-fixture.backup")
        assert not list((root/"data").rglob("apollo-hub-todo-v1.json"))
        # A new process must obtain the same lock and explicitly review the
        # current identity. No automatic replay on native shell shutdown.
        fresh={**review,"identity":identity(after)}
        child=subprocess.run([sys.executable,"-B","-I",str(ROOT/"services/projects/TaskOwnedProcessCandidateR3p3b.py"),
                              "--rehearse",str(root),json.dumps(fresh)],cwd=root,env=env,input="",
                             capture_output=True,text=True,timeout=10)
        assert child.returncode==0,child.stderr
        assert json.loads(child.stdout)["packet"]["digest"]==after["result"]["digest"]
        assert observe(db)==after
        print("R3P4_NATIVE_OWNED_PASS: migrated source, actual Notes/Hub/history/PROJECTS, preserved JSON, new reviewed owner")
if __name__=="__main__":main()
