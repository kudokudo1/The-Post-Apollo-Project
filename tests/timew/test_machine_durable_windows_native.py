"""Placement witness called inside the exact pinned, private Brave XX fixture."""
import json,os,pathlib,subprocess,sys,time

def placement(phase,root,runtime,ipc,msg):
    assert os.environ.get("CI")==os.environ.get("GITHUB_ACTIONS")=="true"
    assert root.is_relative_to(pathlib.Path(os.environ["RUNNER_TEMP"]))
    core=pathlib.Path(os.environ["POST_APOLLO_CORE_ROOT"])
    sys.path.insert(0,str(core/"services/time"))
    os.environ.update(XDG_DATA_HOME=str(root/"timew-local-data"),SWAYSOCK=str(ipc),
                      PATH=str(pathlib.Path(msg).parent)+":"+os.environ["PATH"])
    pathlib.Path(os.environ["XDG_DATA_HOME"]).mkdir(mode=0o700,exist_ok=True)
    from MachineCaptureSaveV2 import capture_and_save
    from MachineSaveBridgeV2 import _verified_receipt
    from MachineRestoreCheckpoint import restore_checkpoint
    from MachineDurableWindowIdentity import FIELD
    def query(kind,payload=None):
        return json.loads(subprocess.check_output([msg,"-r","-t",kind]+([payload] if payload else []),timeout=5))
    def windows():
        def walk(n):
            if n.get("app_id")=="brave-browser" and n.get("shell")=="xdg_shell" and FIELD in n:
                assert n.get("post_apollo_window_lifetime")
                yield n[FIELD],n
            for key in ("nodes","floating_nodes"):
                for c in n.get(key,[]):yield from walk(c)
        return dict(walk(query("get_tree")))
    def command(cid,cmd):
        result=query("command",f"[con_id={cid}] {cmd}")
        assert result and all(r.get("success") is True for r in result),result
    def settle(predicate):
        for _ in range(100):
            rows=windows()
            if predicate(rows):return rows
            time.sleep(.1)
        raise AssertionError("actual placement condition unavailable")
    def rectangles(rows):return {key:r["rect"] for key,r in rows.items()}
    expected_file=root/"timew-geometry-expected"
    rows=windows();assert len(rows)==2
    # Current ordinary geometry contract admits already-floating windows;
    # establish that precondition deliberately in this private fixture only.
    for key,node in rows.items():
        command(node["id"],"floating enable")
    time.sleep(.5)
    for i,key in enumerate(sorted(rows)):
        cid=rows[key]["id"]
        x,y,w,h=(80+i*850,100,780,650) if phase=="save" else (120+i*840,200,720,580)
        command(cid,f"resize set {w} px {h} px")
        time.sleep(.3)
        command(cid,f"move absolute position {x} px {y} px")
        time.sleep(.4)
    time.sleep(.7)
    rows=windows();observed=rectangles(rows)
    assert len(rows)==2 and len({v["x"] for v in observed.values()})==2
    if phase=="save":
        receipt=_verified_receipt(capture_and_save(label="PRIVATE BRAVE EXACT PLACEMENT"))
        assert receipt["verification"]["durable_windows"]==2,receipt
        expected_file.write_text(json.dumps({"checkpoint":receipt["checkpoint"]["id"],"rectangles":observed}))
        print("TIMEW_BRAVE_DURABLE_SAVE_PASS verified atomic complete native geometry")
    else:
        expected=json.loads(expected_file.read_text())
        assert observed!=expected["rectangles"] and set(observed)==set(expected["rectangles"])
        result=restore_checkpoint(expected["checkpoint"])
        assert result["geometry_counts"]["verified"]==2,result
        settle(lambda r:rectangles(r)==expected["rectangles"])
        print("TIMEW_BRAVE_DURABLE_PLACEMENT_PASS exact two cold native rectangles")
