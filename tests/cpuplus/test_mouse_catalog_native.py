#!/usr/bin/env python3
"""Real Quickshell, private headless Sway, synthetic inventory and pointer."""
import json, os, pathlib, subprocess, tempfile, time

ROOT=pathlib.Path(__file__).resolve().parents[2]
W,H=1120,780
def wait(pred, seconds=10):
    end=time.monotonic()+seconds
    while time.monotonic()<end:
        answer=pred()
        if answer:return answer
        time.sleep(.10)
    raise AssertionError("timeout")

with tempfile.TemporaryDirectory(prefix="pa-mouse-catalog-native.") as tmp:
    d=pathlib.Path(tmp);p=d/"config"
    import shutil
    for tree in ("components","widgets/cpuplus","services/input"):
        shutil.copytree(ROOT/tree,p/tree)
    shutil.copyfile(ROOT/"tests/cpuplus/fixtures/MouseCatalogNative.qml",p/"shell.qml")
    # Only the fixture's capability inventory adapter is synthetic. All QML,
    # profile persistence, focused pointer path and selection logic are real.
    fixture={"version":1,"status":"ready","groups":[{"key":"fixture","name":"Fixture Mouse","unique":True,
        "endpoints":[{"identifier":"fixture:mouse","name":"Mouse Buttons","kind":"pointer","unique":True,"codes":[275]}]}]}
    (p/"services/input/MouseButtonInventory.py").write_text("import json\nprint(json.dumps("+repr(fixture)+"))\n")
    for name in ("home","runtime","data","cache","config-home"):
        (d/name).mkdir(mode=0o700)
    env={**os.environ,"HOME":str(d/"home"),"XDG_RUNTIME_DIR":str(d/"runtime"),
        "XDG_DATA_HOME":str(d/"data"),"XDG_CACHE_HOME":str(d/"cache"),
        "XDG_CONFIG_HOME":str(d/"config-home"),"WLR_BACKENDS":"headless","WLR_RENDERER":"pixman",
        "WLR_LIBINPUT_NO_DEVICES":"1","LIBGL_ALWAYS_SOFTWARE":"1","QT_QPA_PLATFORM":"wayland",
        "QT_QUICK_BACKEND":"software","DBUS_SESSION_BUS_ADDRESS":"unix:path="+str(d/"no-bus")}
    for name in ("WAYLAND_DISPLAY","DISPLAY","SWAYSOCK","I3SOCK"):
        env.pop(name,None)
    (d/"sway.conf").write_text(f'xwayland disable\noutput HEADLESS-1 mode --custom {W}x{H}\n'
        'for_window [title="CPU-MOUSE-CATALOG-NATIVE"] floating enable, border none, move position 0 0\n')
    # Reuse the existing private wire helper; the test-only copy accepts an
    # optional explicit side-button code instead of always BTN_LEFT.
    source=(ROOT/"tests/startup/virtual_pointer.c").read_text().replace("if(argc!=5)return 2;","if(argc!=6)return 2;")
    source=source.replace("BTN_LEFT,1u","(uint32_t)atoi(argv[5]),1u").replace("BTN_LEFT,0u","(uint32_t)atoi(argv[5]),0u")
    (d/"ptr.c").write_text(source)
    subprocess.run(["cc",str(d/"ptr.c"),"-lwayland-client","-o",str(d/"pointer")],check=True)
    sw=subprocess.Popen(["sway","-c",str(d/"sway.conf")],env=env,stdout=(d/"sway.log").open("w"),stderr=subprocess.STDOUT)
    qs=None
    try:
        display=wait(lambda:next(iter((d/"runtime").glob("wayland-[0-9]")),None))
        sock=wait(lambda:next(iter((d/"runtime").glob("sway-ipc.*.sock")),None))
        env["WAYLAND_DISPLAY"]=display.name;env["SWAYSOCK"]=str(sock)
        log=d/"qs.log"
        qs=subprocess.Popen(["quickshell","--no-color","--log-rules","qml.debug=true","-p",str(p/"shell.qml")],env=env,stdout=log.open("w"),stderr=subprocess.STDOUT)
        def state():
            lines=[x.split("MOUSE_CATALOG_STATE ",1)[1] for x in log.read_text().splitlines() if "MOUSE_CATALOG_STATE " in x]
            return json.loads(lines[-1]) if lines else {}
        def rect():
            tree=json.loads(subprocess.check_output(["swaymsg","-t","get_tree","-r"],env=env))
            def find(node):
                if node.get("name")=="CPU-MOUSE-CATALOG-NATIVE":return node["rect"]
                for child in node.get("nodes",[])+node.get("floating_nodes",[]):
                    val=find(child)
                    if val:return val
            return find(tree)
        origin=wait(rect)
        def click(name,code=272):
            wait(lambda:state().get("targets",{}).get(name))
            time.sleep(.35)
            t=wait(lambda:state().get("targets",{}).get(name))
            subprocess.run([str(d/"pointer"),str(round(origin["x"]+t["x"])),str(round(origin["y"]+t["y"])),str(W),str(H),str(code)],env=env,check=True)
        def inside(value,bay):
            assert value and bay[0]<=value["x"]-value["w"]/2 and value["x"]+value["w"]/2<=bay[1],(value,bay)
        click("cpuMouseButtonsOpen")
        s=wait(lambda:state().get("open") and state().get("controls") and state())
        inside(s["controls"],s["left"]);inside(s["catalog"],s["middle"]);inside(s["profile"],s["right"]);inside(s["footer"],s["right"]);assert abs(s["footer"]["y"]+s["footer"]["h"]/2-s["bottom"])<1
        footer=s["targets"]["cpuPlusMouseFilterFooter"];inside(footer,s["middle"]);assert abs(footer["y"]+footer["h"]/2-s["bottom"])<1
        assert s["scroll"] is None,s
        wait(lambda:state().get("query")=="ready" and state().get("store") in ("ready","empty"))
        click("cpuMouseGroup_fixture");wait(lambda:state().get("group")=="fixture")
        click("cpuMouseEndpoint_fixture:mouse");wait(lambda:state().get("endpoint")=="fixture:mouse")
        click("cpuMouseSlot_1");wait(lambda:state().get("slot")==1)
        click("cpuMouseButtonLearn");wait(lambda:state().get("learning"))
        click("cpuMouseButtonCapture",275);wait(lambda:state().get("candidate",{}).get("code")==275 if state().get("candidate") else False)
        click("cpuMouseButtonAccept");wait(lambda:state().get("dirty"))
        click("cpuMouseButtonAction")
        click("cpuMouseButtonBack");wait(lambda:state().get("message")=="SAVE OR DISCARD DRAFT FIRST")
        assert state()["open"]
        click("cpuMouseButtonSave");wait(lambda:state().get("saved"))
        if os.environ.get("PA_MOUSE_CATALOG_REVIEW_DIR"):
            subprocess.run(["grim",str(pathlib.Path(os.environ["PA_MOUSE_CATALOG_REVIEW_DIR"])/"compact.png")],env=env,check=True)
        click("cpuMouseButtonBack");wait(lambda:state().get("wide") and not state().get("open"))
        assert state()["scroll"],state()
        click("cpuMouseButtonsOpen");wait(lambda:state().get("open") and state().get("profile"))
        s=state()
        inside(s["controls"],s["left"]);inside(s["catalog"],s["middle"]);inside(s["profile"],s["right"]);inside(s["footer"],s["right"]);assert abs(s["footer"]["y"]+s["footer"]["h"]/2-s["bottom"])<1
        footer=s["targets"]["cpuPlusMouseFilterFooter"];inside(footer,s["middle"]);assert abs(footer["y"]+footer["h"]/2-s["bottom"])<1
        assert s["wide"] and s["slot"]==1 and s["rows"][0]["code"]==275 and s["saved"],s
        if os.environ.get("PA_MOUSE_CATALOG_REVIEW_DIR"):
            subprocess.run(["grim",str(pathlib.Path(os.environ["PA_MOUSE_CATALOG_REVIEW_DIR"])/"wide.png")],env=env,check=True)
        print("MOUSE CATALOG NATIVE PASS // COMPACT WIDE TRUE POINTER LEARN SAVE BACK SAME OWNER",flush=True)
    except Exception:
        if qs is not None:print(log.read_text()[-18000:])
        raise
    finally:
        if qs is not None:
            qs.terminate()
            try:qs.wait(timeout=3)
            except subprocess.TimeoutExpired:qs.kill();qs.wait()
        sw.terminate()
        try:sw.wait(timeout=3)
        except subprocess.TimeoutExpired:sw.kill();sw.wait()
