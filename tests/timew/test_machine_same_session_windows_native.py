#!/usr/bin/env python3
"""Guarded GitHub-only private SwayPX fixture, actual ordinary SAVE/RESTORE."""
import json,os,pathlib,subprocess,sys,time
runtime=pathlib.Path(sys.argv[1]);wayland=sys.argv[2]
assert os.environ.get("CI")==os.environ.get("GITHUB_ACTIONS")=="true"
assert runtime.is_relative_to(pathlib.Path(os.environ["RUNNER_TEMP"])) and wayland.startswith("wayland-")
root=pathlib.Path(os.environ["POST_APOLLO_CORE_ROOT"])
sys.path.insert(0,str(root/"services/time"))
from MachineCaptureSaveV2 import capture_and_save
from MachineRestoreCheckpoint import restore_checkpoint
foot=os.environ["STAGE_DIRECTOR_TEST_FOOT"];msg=os.environ["STAGE_DIRECTOR_TEST_SWAYMSG"]
paths=list(runtime.glob("sway-ipc.*.sock"));assert len(paths)==1 and paths[0].is_socket()
os.environ.update(HOME=str(runtime/"home"),XDG_CONFIG_HOME=str(runtime/"config-home"),
                  XDG_DATA_HOME=str(runtime/"data"),XDG_RUNTIME_DIR=str(runtime),
                  WAYLAND_DISPLAY=wayland,SWAYSOCK=str(paths[0]),PATH=str(pathlib.Path(msg).parent)+":"+os.environ["PATH"])
for k in ("HOME","XDG_CONFIG_HOME","XDG_DATA_HOME"):pathlib.Path(os.environ[k]).mkdir(mode=0o700,exist_ok=True)
os.environ.pop("DISPLAY",None)
app="pa-timew-duplicate-ci";actors=[]
def query(kind,payload=None):
    return json.loads(subprocess.check_output([msg,"-r","-t",kind]+([payload] if payload else []),timeout=4))
def windows():
    def walk(node):
        if node.get("app_id")==app and "post_apollo_window_lifetime" in node:yield node["id"],node["rect"]
        for key in ("nodes","floating_nodes"):
            for child in node.get(key,[]):yield from walk(child)
    return dict(walk(query("get_tree")))
def wait_for(predicate):
    for _ in range(100):
        rows=windows()
        if predicate(rows):return rows
        time.sleep(.1)
    raise AssertionError(f"native window condition unavailable; latest disposable rectangles: {rows}")
def create():
    # This is an exact-pixel geometry contract, not a terminal grid-size test.
    # Foot 1.27 otherwise rounds floating geometry to whole character cells;
    # repeating a saved rounded container dimension can request another size.
    actors.append(subprocess.Popen([foot,"--app-id="+app,"--window-size-pixels=480x340",
        "-o","main.resize-by-cells=no","-o","main.resize-delay-ms=0","/usr/bin/sleep","100"],
        stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL))
def command(cid,text):
    rows=query("command",f"[con_id={cid}] {text}")
    assert rows and all(x.get("success") is True for x in rows),rows
try:
    create();a=next(iter(wait_for(lambda r:len(r)==1)))
    create();b=next(x for x in wait_for(lambda r:len(r)==2) if x!=a)
    for cid,x in ((a,60),(b,460)):
        command(cid,"floating enable");command(cid,"border none");time.sleep(.25)
        command(cid,"resize set 340 px 250 px");command(cid,f"move absolute position {x} px 100 px")
    target=wait_for(lambda r:len(r)==2 and all(r[cid]=={"x":x,"y":100,"width":340,"height":250} for cid,x in ((a,60),(b,460))))
    print("TIMEW_NATIVE_DUPLICATE_SAVED_RECTANGLES",json.dumps(target),flush=True)
    saved=capture_and_save(label="NATIVE DUPLICATE WINDOWS")
    assert saved["same_session_windows"]==2,saved
    for cid,x in ((a,100),(b,500)):
        command(cid,"resize set 260 px 200 px");command(cid,f"move absolute position {x} px 300 px")
    disturbed=wait_for(lambda r:len(r)==2 and all(r[cid]=={"x":x,"y":300,"width":260,"height":200} for cid,x in ((a,100),(b,500))))
    assert disturbed!=target
    print("TIMEW_NATIVE_DUPLICATE_DISTURBED_RECTANGLES",json.dumps(disturbed),flush=True)
    result=restore_checkpoint(saved["checkpoint"]["id"])
    assert result["geometry_counts"]["verified"]==2,result
    assert wait_for(lambda r:r==target)==target
    command(a,"kill");wait_for(lambda r:len(r)==1);create()
    new=wait_for(lambda r:len(r)==2);assert a not in new
    result=restore_checkpoint(saved["checkpoint"]["id"])
    assert result["geometry_counts"]["unavailable"]==2 and windows()==new,result
    print("TIMEW_NATIVE_DUPLICATE_RESTORE_PASS exact two same-app rectangles, replacement refused")
finally:
    for p in actors:
        if p.poll() is None:p.terminate()
    for p in actors:
        try:p.wait(timeout=3)
        except subprocess.TimeoutExpired:p.kill();p.wait()
