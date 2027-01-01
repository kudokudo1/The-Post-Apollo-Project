#!/usr/bin/env python3
"""Ordinary complete three-plus and nested tiled split tree: two private Sway outputs.

NEVER connects to the user's SWAYSOCK. All swaymsg calls use -s with the
new child's socket inside a private TemporaryDirectory. No live UI wiring.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import re
import signal
import socket
import subprocess
import sys
import tempfile
import time

# Fail shut in normal desktops, even if the operator runs this test by mistake.
if os.environ.get("CI") != "true" or os.environ.get("GITHUB_ACTIONS") != "true":
    raise SystemExit("Normal Restore headless integration is only enabled on GitHub Actions")

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "services" / "time"))
from MachineMoveJournal import MoveJournal, suggested_path
from MachineCheckpointStore import save, load
from MachineMoveApproval import MoveApprovalGate
from MachineWindowMovePilot import MoveRefused, execute_one, preview_one
from MachineMoveApply import apply_one, ApplyError
from MachineWindowResolver import _walk_live
from MachineCaptureSaveV2 import capture_and_save, stable_geometry
from MachineGeometryStoreV2 import load_geometry
from MachineOrdinarySplitGeometry import _stable,_index,_shape,_desc,_leaf_order

APP = "machine-two-h1"
NEW_APP = "machine-two-v2"
ANCHOR = "machine-two-extra"


def wait_for(fn, *, seconds=24, label="state"):
    deadline = time.monotonic() + seconds
    last = None
    while time.monotonic() < deadline:
        try:
            value = fn()
            if value:
                return value
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            last = str(exc)
        time.sleep(.2)
    raise AssertionError("TIMEOUT " + label + (": " + last if last else ""))


def stop_group(process):
    if process is None or process.poll() is not None:
        return
    try:
        os.killpg(process.pid, signal.SIGTERM)
        process.wait(timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except OSError:
            pass
        process.wait(timeout=5)


with tempfile.TemporaryDirectory(prefix="machine-split-tree-") as tmp:
    base = Path(tmp)
    runtime = base / "runtime"
    runtime.mkdir(mode=0o700)
    conf = base / "sway.conf"
    conf.write_text(
        "xwayland disable\n"
        "default_border pixel 3\n"
        "focus_follows_mouse no\n"
        "output * mode 1024x768\n", encoding="utf-8")
    # The child session is independent of any user's Wayland/Sway/DBus sockets.
    env = os.environ.copy()
    for key in ("SWAYSOCK", "I3SOCK", "WAYLAND_DISPLAY", "WAYLAND_SOCKET",
                "DISPLAY", "DBUS_SESSION_BUS_ADDRESS"):
        env.pop(key, None)
    env.update({
        "HOME": str(base), "XDG_RUNTIME_DIR": str(runtime),
        "XDG_CONFIG_HOME": str(base / "config"),
        "XDG_DATA_HOME": str(base / "data"),
        "XDG_SESSION_TYPE": "wayland",
        "WLR_BACKENDS": "headless",
        "WLR_HEADLESS_OUTPUTS": "2",
        "WLR_RENDERER": "pixman",
        "WLR_LIBINPUT_NO_DEVICES": "1",
    })
    log = (base / "sway.log").open("wb")
    clients_log = (base / "clients.log").open("wb")
    compositor = None
    clients = []
    try:
        compositor = subprocess.Popen(
            ["sway", "--config", str(conf)],
            env=env, stdin=subprocess.DEVNULL,
            stdout=log, stderr=subprocess.STDOUT,
            start_new_session=True)
        def find_socket():
            if compositor.poll() is not None:
                raise AssertionError("headless sway exited early")
            possible = list(runtime.glob("sway-ipc.*.sock"))
            if len(possible) != 1 or not possible[0].is_socket():
                return None
            found = possible[0].resolve()
            if found.parent != runtime:
                raise AssertionError("IPC socket escaped temporary runtime")
            return str(found)
        ipc = wait_for(find_socket, label="private Sway IPC socket")

        def ipc_run(argv, **kw):
            if not argv or argv[0] != "swaymsg":
                raise AssertionError("unexpected executable")
            if any(str(item).find(";") >= 0 for item in argv):
                raise AssertionError("multi-command injection")
            return subprocess.run(
                ["swaymsg", "-s", ipc, *argv[1:]], env=env, **kw)

        def read(argv, **kw):
            if argv not in (
                ["swaymsg", "-r", "-t", "get_outputs"],
                ["swaymsg", "-r", "-t", "get_workspaces"],
                ["swaymsg", "-r", "-t", "get_tree"]):
                raise AssertionError("unexpected Sway read path")
            return ipc_run(argv, **kw)

        def get(typ):
            return json.loads(ipc_run(
                ["swaymsg", "-r", "-t", typ], capture_output=True,
                check=True, timeout=3, shell=False).stdout)

        def find_wayland():
            possible = [p for p in runtime.glob("wayland-*") if p.is_socket()]
            return possible[0].name if len(possible) == 1 else None
        wayland_display = wait_for(find_wayland, label="private Wayland socket")
        client_env = dict(env, WAYLAND_DISPLAY=wayland_display, SWAYSOCK=ipc)
        def outputs():
            return sorted((o for o in get("get_outputs") if o.get("active")),key=lambda o:o["name"])
        out=wait_for(lambda:outputs() if len(outputs())==2 else None,label="two private outputs")
        first,second=[o["name"] for o in out]
        assert all(re.fullmatch(r"HEADLESS-[0-9]+",name) for name in (first,second))
        H1,H2,H3,N1,N2,N3,EXTRA=("machine-tree-h1","machine-tree-h2","machine-tree-h3",
            "machine-tree-n1","machine-tree-n2","machine-tree-n3","machine-tree-extra")
        def command(text):
            reply=ipc_run(["swaymsg","-r","-t","command",text],capture_output=True,check=True,timeout=3,shell=False)
            parsed=json.loads(reply.stdout);assert len(parsed)==1 and parsed[0]["success"],(text,parsed)
        def start(app):
            p=subprocess.Popen(["foot","--app-id="+app,"sleep","150"],env=client_env,
                stdin=subprocess.DEVNULL,stdout=clients_log,stderr=subprocess.STDOUT,start_new_session=True)
            clients.append(p);return p
        def windows():return _walk_live(get("get_tree"))
        def find(app):return next((w for w in windows() if w["app_id"]==app),None)
        def launch(app):
            p=start(app);return p,wait_for(lambda:find(app),label=app)["con_id"]
        def geometry():
            time.sleep(.18);return stable_geometry(read_runner=read)
        def root(workspace):
            time.sleep(.18);return _stable(workspace,read)[2]
        def rects(geo):
            return {w["app_id"]:(w["workspace"],w["output"],w["rect"],w["floating"]) for w in geo["windows"]}
        for name,x in ((first,0),(second,1024)):command(f"output {name} position {x} 0")
        command(f"workspace 12 output {first}");command(f"workspace 13 output {second}")
        command(f"focus output {first}");command("workspace 12")
        _,h1=launch(H1);_,h2=launch(H2);_,h3=launch(H3)
        command(f"[con_id={h3}] layout splith")
        time.sleep(.3)
        print("FLAT_SETUP",json.dumps(_desc(root("12"))))
        command(f"[con_id={h1}] resize shrink right 30 px")
        command(f"[con_id={h2}] resize grow right 40 px")
        command(f"focus output {second}");command("workspace 13")
        _,n1=launch(N1);_,n2=launch(N2)
        command(f"[con_id={n2}] split v")
        _,n3=launch(N3)
        nested=root("13")
        print("NESTED_SETUP",json.dumps(_desc(nested)))
        assert len(nested["children"])==2 and nested["children"][0]["app"]==N1
        group=nested["children"][1]
        assert group["layout"]=="splitv" and _leaf_order(group)==[N2,N3]
        group_id=group["cid"]
        command(f"[con_id={n1}] resize grow right 80 px")
        command(f"[con_id={n2}] resize grow down 50 px")
        original=geometry();saved_flat=root("12");saved_nested=root("13")
        saved_rects=rects(original)
        print("SPLIT_TREE_NATIVE_SAVED",json.dumps(saved_rects),json.dumps(_desc(saved_flat)),json.dumps(_desc(saved_nested)))
        assert len(saved_flat["children"])==3 and _leaf_order(saved_flat)==[H1,H2,H3]
        assert _leaf_order(saved_nested)==[N1,N2,N3] and all(not row[3] for row in saved_rects.values())
        data=Path(client_env["XDG_DATA_HOME"]);data.mkdir(parents=True)
        os.environ["XDG_DATA_HOME"]=str(data)
        saved=capture_and_save(label="NATIVE COMPLETE SPLIT TREE",read_runner=read);cid=saved["checkpoint"]["id"]
        stored=load_geometry(cid)["geometry"];assert rects(stored)==saved_rects
        artifact=Path(os.environ.get("TIMEW_SPLIT_TREE_ARTIFACT_DIR",base/"screens"));artifact.mkdir(parents=True,exist_ok=True)
        def screen(stage):
            for i,name in enumerate((first,second)):
                path=artifact/(stage+f"-split-output-{i}.png")
                subprocess.run(["grim","-o",name,str(path)],env=client_env,check=True,timeout=4)
                assert path.read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
        screen("saved")
        # Disturb actual flat order and adjacent sizes. On the nested tree,
        # swap internal group with its exact sibling, resize that group
        # directionally, and reverse the group's two actual leaves.
        command(f"[con_id={h1}] swap container with con_id {h3}")
        command(f"[con_id={h3}] resize grow right 50 px")
        command(f"[con_id={group_id}] swap container with con_id {n1}")
        changed=root("13");assert _leaf_order(changed)==[N2,N3,N1],_desc(changed)
        command(f"[con_id={group_id}] resize grow right 70 px")
        command(f"[con_id={n2}] swap container with con_id {n3}")
        command(f"[con_id={n3}] resize shrink down 40 px")
        changed=geometry();assert rects(changed)!=saved_rects
        print("SPLIT_TREE_NATIVE_DISTURBED",json.dumps(rects(changed)))
        command(f"focus output {first}");command("workspace 12")
        command(f"focus output {second}");command("workspace 13")
        screen("disturbed")
        def restore():
            result=subprocess.run([sys.executable,"-B","-I",str(ROOT/"services/time/MachineRestoreCheckpoint.py"),"restore",cid],
                                  env=client_env,capture_output=True,timeout=90,check=True)
            return json.loads(result.stdout)
        result=restore()
        print("SPLIT_TREE_NATIVE_RESULT",json.dumps(result))
        pending=MoveJournal(suggested_path()).pending()
        if pending:print("SPLIT_TREE_NATIVE_PENDING",json.dumps(pending))
        current=geometry()
        print("SPLIT_TREE_NATIVE_CURRENT",json.dumps(rects(current)))
        assert result["status"]=="complete" and result["tiled_geometry_counts"]=={"verified":6,"unsupported":0,"uncertain":0},result
        assert rects(current)==saved_rects and _desc(root("12"))==_desc(saved_flat) and _desc(root("13"))==_desc(saved_nested),result
        assert find(H1)["con_id"]==h1 and find(H2)["con_id"]==h2 and find(H3)["con_id"]==h3
        assert find(N1)["con_id"]==n1 and find(N2)["con_id"]==n2 and find(N3)["con_id"]==n3
        assert root("13")["children"][1]["cid"]==group_id and not pending
        screen("restored")
        repeat=restore();assert repeat["counts"]["in_place"]==6 and repeat["tiled_geometry_counts"]["verified"]==6,repeat
        # Cold relaunch produces a different flat grouping and new IDs.
        # Kill only the fixture child processes, never the user's apps.
        command("workspace 14")
        for p in clients[3:6]:stop_group(p)
        wait_for(lambda:not any(find(app) for app in (N1,N2,N3)),label="closed original nested fixture")
        wait_for(lambda:not any(w["name"]=="13" for w in get("get_workspaces")),label="old empty workspace retired")
        command(f"focus output {second}");command("workspace 13")
        _,new_n3=launch(N3);_,new_n1=launch(N1);_,new_n2=launch(N2)
        cold=root("13")
        assert len(cold["children"])==3 and cold["layout"]=="splith",_desc(cold)
        assert {new_n1,new_n2,new_n3}.isdisjoint({n1,n2,n3})
        print("SPLIT_REBUILD_NATIVE_COLD",json.dumps(_desc(cold)))
        screen("cold-flat")
        rebuilt=restore()
        print("SPLIT_REBUILD_NATIVE_RESULT",json.dumps(rebuilt))
        assert rebuilt["status"]=="complete" and rebuilt["tiled_geometry_counts"]["verified"]==6,rebuilt
        assert rects(geometry())==saved_rects and _desc(root("13"))==_desc(saved_nested)
        assert [find(app)["con_id"] for app in (N1,N2,N3)]==[new_n1,new_n2,new_n3]
        assert not MoveJournal(suggested_path()).pending()
        screen("rebuilt")
        # Changed existing membership of split subgroups, not new IDs.
        command(f"[con_id={new_n1}] swap container with con_id {new_n2}")
        assert _desc(root("13"))!=_desc(saved_nested)
        # And an existing nested group that should become three flat tiles.
        command(f"[con_id={h2}] split v")
        command(f"[con_id={h3}] move left")
        assert len(root("12")["children"])==2
        print("SPLIT_REGROUP_NATIVE_BEFORE",json.dumps(_desc(root("12"))),json.dumps(_desc(root("13"))))
        screen("regroup-disturbed")
        regrouped=restore()
        print("SPLIT_REGROUP_NATIVE_RESULT",json.dumps(regrouped))
        assert regrouped["status"]=="complete" and regrouped["tiled_geometry_counts"]["verified"]==6,regrouped
        assert rects(geometry())==saved_rects and _desc(root("12"))==_desc(saved_flat) and _desc(root("13"))==_desc(saved_nested)
        assert [find(app)["con_id"] for app in (N1,N2,N3)]==[new_n1,new_n2,new_n3]
        assert [find(app)["con_id"] for app in (H1,H2,H3)]==[h1,h2,h3]
        assert not MoveJournal(suggested_path()).pending()
        screen("regrouped")
        command(f"focus output {first}");command("workspace 12")
        _,extra_id=launch(EXTRA);before_extra=rects(geometry())
        refused=restore();after_extra=rects(geometry())
        assert after_extra==before_extra and refused["tiled_geometry_counts"]["unsupported"]==3,refused
        assert refused["status"]=="partial" and not MoveJournal(suggested_path()).pending()
        assert load_geometry(cid)["geometry"]==stored
        # Independent deeper four-leaf alternating group (two group levels).
        command(f"focus output {first}");command("workspace 15")
        D1,D2,D3,D4=("machine-tree-d1","machine-tree-d2","machine-tree-d3","machine-tree-d4")
        _,d1=launch(D1);_,d2=launch(D2)
        command(f"[con_id={d2}] split v")
        _,d3=launch(D3)
        command(f"[con_id={d3}] split h")
        _,d4=launch(D4)
        deep=root("15")
        assert _desc(deep)=={"layout":"splith","children":[{"app_id":D1},{"layout":"splitv","children":[{"app_id":D2},{"layout":"splith","children":[{"app_id":D3},{"app_id":D4}]}]}]},_desc(deep)
        deep_geo=geometry();deep_rects=rects(deep_geo)
        cid=capture_and_save(label="NATIVE DEEP GROUP",read_runner=read)["checkpoint"]["id"]
        command(f"[con_id={d1}] swap container with con_id {d3}")
        assert _desc(root("15"))!=_desc(deep)
        print("SPLIT_DEEP_NATIVE_BEFORE",json.dumps(_desc(root("15"))))
        deep_result=restore()
        print("SPLIT_DEEP_NATIVE_RESULT",json.dumps(deep_result))
        assert deep_result["status"]=="complete",deep_result
        assert _desc(root("15"))==_desc(deep) and rects(geometry())==deep_rects
        assert [find(app)["con_id"] for app in (D1,D2,D3,D4)]==[d1,d2,d3,d4]
        assert not MoveJournal(suggested_path()).pending()
        print("MACHINE COMPLETE SPLIT TREE NATIVE PASS // actual flat three/nested three, same-parent group and leaf swaps, directional adjacent sizes, exact six rectangles, unchanged internal IDs for matched topology, cold regrouped IDs and unrelated refusal")
    finally:
        for p in clients:
            stop_group(p)
        stop_group(compositor)
        clients_log.close()
        log.close()
