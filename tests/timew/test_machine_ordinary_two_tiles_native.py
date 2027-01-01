#!/usr/bin/env python3
"""Ordinary complete two-tile Restore: two real private Sway outputs, normal CLI.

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
from MachineOrdinaryTiledGeometry import _two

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


with tempfile.TemporaryDirectory(prefix="machine-two-tiles-") as tmp:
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
        H1,H2,V1,V2,EXTRA="machine-two-h1","machine-two-h2","machine-two-v1","machine-two-v2","machine-two-extra"
        def command(text):
            reply=ipc_run(["swaymsg","-r","-t","command",text],capture_output=True,check=True,timeout=3,shell=False)
            parsed=json.loads(reply.stdout);assert len(parsed)==1 and parsed[0]["success"],(text,parsed)
        def start(app):
            p=subprocess.Popen(["foot","--app-id="+app,"sleep","120"],env=client_env,
                stdin=subprocess.DEVNULL,stdout=clients_log,stderr=subprocess.STDOUT,start_new_session=True)
            clients.append(p);return p
        def windows():return _walk_live(get("get_tree"))
        def find(app):return next((w for w in windows() if w["app_id"]==app),None)
        def launch(app):
            p=start(app);return p,wait_for(lambda:find(app),label=app)["con_id"]
        def geometry():
            # Configuration changes are fixture-only; allow real clients to
            # commit their new surfaces before taking stable observations.
            time.sleep(.18);return stable_geometry(read_runner=read)
        def tile_order(geo,workspace):
            ws=next(w for w in geo["workspaces"] if w["name"]==workspace)
            path,keys=_two(ws);by_key={w["window_key"]:w for w in geo["windows"]}
            return path,[by_key[k]["app_id"] for k in keys]
        def rects(geo):
            return {w["app_id"]:(w["workspace"],w["output"],w["rect"],w["floating"]) for w in geo["windows"]}
        for name,x in ((first,0),(second,1024)):command(f"output {name} position {x} 0")
        command(f"workspace 12 output {first}");command(f"workspace 13 output {second}")
        command(f"focus output {first}");command("workspace 12")
        p1,h1=launch(H1);p2,h2=launch(H2)
        command(f"[con_id={h2}] layout splith");time.sleep(.2)
        command(f"[con_id={h1}] resize set width 410 px")
        command(f"focus output {second}");command("workspace 13")
        p3,v1=launch(V1);p4,v2=launch(V2)
        command(f"[con_id={v2}] layout splitv");time.sleep(.2)
        command(f"[con_id={v1}] resize set height 330 px")
        original=geometry();h_layout,h_order=tile_order(original,"12");v_layout,v_order=tile_order(original,"13")
        saved_rects=rects(original)
        print("TWO_TILE_NATIVE_SAVED",json.dumps(saved_rects),h_layout,h_order,v_layout,v_order)
        assert h_layout[-1]=="splith" and v_layout[-1]=="splitv"
        assert set(h_order)=={H1,H2} and set(v_order)=={V1,V2}
        assert all(not row[3] for row in saved_rects.values())
        data=Path(client_env["XDG_DATA_HOME"]);applications=data/"applications";applications.mkdir(parents=True)
        (applications/(V2+".desktop")).write_text("[Desktop Entry]\nType=Application\nName=Disposable tiled relaunch\nExec=foot --app-id="+V2+" sleep 120\nTerminal=false\n")
        os.environ["XDG_DATA_HOME"]=str(data)
        saved=capture_and_save(label="NATIVE TWO-TILE GEOMETRY",read_runner=read);cid=saved["checkpoint"]["id"]
        stored=load_geometry(cid)["geometry"];assert rects(stored)==saved_rects
        artifact=Path(os.environ.get("TIMEW_TWO_TILE_ARTIFACT_DIR",base/"screens"));artifact.mkdir(parents=True,exist_ok=True)
        def screen(stage):
            for i,name in enumerate((first,second)):
                path=artifact/(stage+f"-tile-output-{i}.png")
                subprocess.run(["grim","-o",name,str(path)],env=client_env,check=True,timeout=4)
                assert path.read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
        screen("saved")
        # Real reversed sibling order and changed split. Close second vertical
        # app; normal desktop launcher will reopen it as an ordinary tiled app.
        command(f"[con_id={h1}] swap container with con_id {h2}")
        order=tile_order(geometry(),"12")[1];assert order==list(reversed(h_order)),order
        command(f"[con_id={find(order[0])['con_id']}] resize set width 650 px")
        stop_group(p4);wait_for(lambda:not find(V2),label="saved vertical tile closed")
        command(f"focus output {second}");command("workspace 13")
        screen("disturbed")
        def restore():
            result=subprocess.run([sys.executable,"-B","-I",str(ROOT/"services/time/MachineRestoreCheckpoint.py"),"restore",cid],
                                  env=client_env,capture_output=True,timeout=60,check=True)
            return json.loads(result.stdout)
        result=restore()
        print("TWO_TILE_NATIVE_RESULT",json.dumps(result))
        pending=MoveJournal(suggested_path()).pending()
        if pending:print("TWO_TILE_NATIVE_PENDING",json.dumps(pending))
        current=geometry()
        print("TWO_TILE_NATIVE_CURRENT",json.dumps(rects(current)))
        assert result["status"]=="complete" and result["tiled_geometry_counts"]=={"verified":4,"unsupported":0,"uncertain":0},result
        assert result["counts"]["opened"]==1 and rects(current)==saved_rects,result
        assert tile_order(current,"12")[1]==h_order and tile_order(current,"13")[1]==v_order
        assert find(H1)["con_id"]==h1 and find(H2)["con_id"]==h2 and find(V1)["con_id"]==v1 and find(V2)["con_id"]!=v2
        assert not pending
        command(f"focus output {first}");command("workspace 12")
        command(f"focus output {second}");command("workspace 13")
        screen("restored")
        repeat=restore();assert repeat["counts"]["in_place"]==4 and repeat["tiled_geometry_counts"]["verified"]==4,repeat
        # A new third tile must prevent altering the complete affected split.
        command(f"focus output {first}");command("workspace 12")
        unrelated,extra=launch(EXTRA);before_extra=rects(geometry())
        refused=restore();after_extra=rects(geometry())
        assert after_extra==before_extra and refused["tiled_geometry_counts"]["unsupported"]==2,refused
        assert refused["status"]=="partial" and not MoveJournal(suggested_path()).pending()
        assert load_geometry(cid)["geometry"]==stored
        print("MACHINE TWO TILE NATIVE PASS // real horizontal reversed sibling and resized split; vertical cold app; exact both rectangles per split; no extra tile mutation")
    finally:
        for p in clients:
            stop_group(p)
        stop_group(compositor)
        clients_log.close()
        log.close()
