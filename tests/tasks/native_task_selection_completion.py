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
        env.update(POST_APOLLO_R3M1_FIXTURE=str(db),PA_TASK_CAPTURE_DIR=str(root))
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
        from PIL import Image
        im=Image.open(root/"selected-task-row.png").convert("RGBA");w,h=im.size
        assert h==22 and w>=300, (w,h)
        yellow=(242,190,78);magenta=(199,78,199)
        near=lambda pixel,ink,delta=4:pixel[3]>240 and all(abs(a-b)<=delta for a,b in zip(pixel[:3],ink))
        # A long solid yellow run in the title/gaps, not a 10% tinted box.
        assert sum(near(im.getpixel((x,3)),yellow) for x in range(w))>w*.45,"selected face must be solid yellow"
        # Outer 1px magenta face outline extends across the whole actual row.
        xs=[x for x in range(w) if near(im.getpixel((x,0)),magenta)]
        assert len(xs)>w*.75 and max(xs)-min(xs)>w*.75,"square full selected border"
        assert near(im.getpixel((min(xs),h-1)),magenta) and near(im.getpixel((max(xs),h-1)),magenta),"square bottom corners"
        capture_dir=os.environ.get("PA_TASK_SELECTION_OUT")
        if capture_dir:
            Path(capture_dir).mkdir(parents=True,exist_ok=True);shutil.copyfile(root/"selected-task-row.png",Path(capture_dir)/("selected-task-row-"+os.environ.get("PA_TASK_SCALE","small")+".png"))
        print("TASK_SELECTED_FACE_PIXELS_PASS")
        result=read(db)["state"];assert result["revision"]==4
        before={x["id"]:x for x in old["model"]["tasks"]};after={x["id"]:x for x in result["model"]["tasks"]}
        assert before.keys()==after.keys() and all(before[k]==after[k] for k in before if k!="t1")
        assert after["t1"]["done"] is not before["t1"]["done"] and after["t1"]["title"]==before["t1"]["title"]
        print("TASK_SELECTION_PERSISTENT_PASS")
if __name__=="__main__":main()
