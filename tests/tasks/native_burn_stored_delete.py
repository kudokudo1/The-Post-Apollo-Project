"""Run native pointer actions against the real disposable task writer and notification history."""
import os, json, shutil, subprocess, sys, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(Path(__file__).parent/"fixtures"))
from TaskHierarchySqliteR3c2 import initialize,read
from test_task_shared_projection_r3l1 import local_state

def main():
    assert os.environ.get("GITHUB_ACTIONS")=="true" and os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1"
    with tempfile.TemporaryDirectory(prefix="tasks-r3l3-") as tmp:
        root=Path(tmp);db=root/"hierarchy-r3c2.db";(root/"R3L3_TEST_ONLY").write_bytes(b"R3L3_SYNTHETIC_ONLY\n")
        old=local_state();initialize(db,old)
        env=os.environ.copy()
        for k,n in [("HOME","home"),("XDG_CONFIG_HOME","config"),("XDG_DATA_HOME","data"),("XDG_STATE_HOME","state"),("XDG_CACHE_HOME","cache")]:
            p=root/n;p.mkdir(mode=0o700);env[k]=str(p)
        env.update(POST_APOLLO_R3M1_FIXTURE=str(db),BURN_PREVIEW_DIR=str(root))
        fixture=ROOT/"ci-burn-stored-delete.qml"
        shutil.copyfile(ROOT/"tests/fixtures/BurnStoredDeleteNative.qml",fixture)
        try:
            proc=subprocess.run(["quickshell","--no-color","-p",str(fixture)],cwd=ROOT,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=40)
        finally:fixture.unlink(missing_ok=True)
        assert proc.returncode==0 and "BURN_NATIVE_PASS" in proc.stdout,(proc.returncode,proc.stdout[-64000:])
        d=read(db)["state"];assert d["revision"]==2 and d["model"]["tasks"]==[x for x in old["model"]["tasks"] if x["id"]!="t1"]
        history=list((root/"data").rglob("notifications-history.json"));assert len(history)==1
        rows=json.loads(history[0].read_text())["notifications"];assert [x["id"] for x in rows if x["id"] in ("burn-a","burn-b")]==["burn-a"],[(x.get("id"),x.get("sourceId")) for x in rows]
        # Real visual capture, not source-only check: gradient warm outline and pale inner ink survive native small buttons.
        from PIL import Image
        for path in [root/"notification-burn.png",root/"task-burn.png"]:
            im=Image.open(path).convert("RGBA");colors=list(im.getdata())
            assert any(a>100 and r>180 and g>90 and b<100 for r,g,b,a in colors)
            assert any(a>100 and r>130 and g>160 and b>160 and g>r and b>r for r,g,b,a in colors),(path.name,sorted(colors,key=lambda c:min(c[:3]),reverse=True)[:16])
        print("BURN_PERSISTENT_NATIVE_PASS exact stored task and history readback, actual warm and pale artwork pixels")
if __name__=="__main__":main()
