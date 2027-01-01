#!/usr/bin/env python3
"""Ordinary exact floating Restore: two real private Sway outputs, normal CLI.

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

APP = "machine-geometry-window"
NEW_APP = "machine-geometry-relaunch"
ANCHOR = "machine-geometry-anchor"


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


with tempfile.TemporaryDirectory(prefix="machine-ordinary-geometry-") as tmp:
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
        active=wait_for(lambda: outputs() if len(outputs())==2 else None,label="two private outputs")
        first,second=[o["name"] for o in active]
        assert all(re.fullmatch(r"HEADLESS-[0-9]+",name) for name in (first,second))
        def command(text):
            reply=ipc_run(["swaymsg","-r","-t","command",text],capture_output=True,check=True,timeout=3,shell=False)
            parsed=json.loads(reply.stdout);assert len(parsed)==1 and parsed[0]["success"],(text,parsed)
        command(f"output {first} position 0 0")
        command(f"output {second} position 1024 0")
        command(f"workspace 12 output {first}")
        command(f"workspace 13 output {second}")
        command(f"workspace 14 output {second}")
        def start(app):
            p=subprocess.Popen(["foot","--app-id="+app,"sleep","120"],env=client_env,
                stdin=subprocess.DEVNULL,stdout=clients_log,stderr=subprocess.STDOUT,start_new_session=True)
            clients.append(p);return p
        def windows():
            return _walk_live(get("get_tree"))
        def find(app):
            return next((w for w in windows() if w["app_id"]==app),None)
        def exact(app):
            return next(w for w in stable_geometry(read_runner=read)["windows"] if w["app_id"]==app)
        command(f"focus output {first}");command("workspace 12")
        existing=start(APP);existing_id=wait_for(lambda:find(APP),label="existing Foot")["con_id"]
        command(f"[con_id={existing_id}] floating enable")
        time.sleep(.25)
        command(f"[con_id={existing_id}] resize set 430 px 300 px")
        command(f"[con_id={existing_id}] move absolute position 120 px 100 px")
        command(f"focus output {second}");command("workspace 13")
        prior=start(NEW_APP);prior_id=wait_for(lambda:find(NEW_APP),label="saved cold Foot")["con_id"]
        command(f"[con_id={prior_id}] floating enable")
        time.sleep(.25)
        command(f"[con_id={prior_id}] resize set 380 px 270 px")
        command(f"[con_id={prior_id}] move absolute position 1124 px 160 px")
        time.sleep(.3)
        original={app:exact(app) for app in (APP,NEW_APP)}
        print("NATIVE SAVED WINDOW RECT INPUT",json.dumps({k:{"workspace":v["workspace"],"output":v["output"],"rect":v["rect"]} for k,v in original.items()}))
        assert original[APP]["workspace"]=="12" and original[APP]["output"]==first,original[APP]
        assert original[NEW_APP]["workspace"]=="13" and original[NEW_APP]["output"]==second,original[NEW_APP]
        assert original[APP]["floating"] and original[NEW_APP]["floating"]
        data=Path(client_env["XDG_DATA_HOME"]);applications=data/"applications";applications.mkdir(parents=True)
        (applications/(NEW_APP+".desktop")).write_text("[Desktop Entry]\nType=Application\nName=Synthetic cold geometry\nExec=foot --app-id="+NEW_APP+" sleep 120\nTerminal=false\n")
        os.environ["XDG_DATA_HOME"]=str(data)
        # Actual capture writer and exact paired geometry, not a hand-built record.
        saved=capture_and_save(label="NATIVE FLOATING GEOMETRY",read_runner=read)
        cid=saved["checkpoint"]["id"]
        stored=load(cid)["document"];geo=load_geometry(cid)["geometry"]
        stored_rects={w["app_id"]:w["rect"] for w in geo["windows"]}
        assert stored_rects=={app:original[app]["rect"] for app in (APP,NEW_APP)}
        artifact=Path(os.environ.get("TIMEW_GEOMETRY_ARTIFACT_DIR",base/"screens"))
        artifact.mkdir(parents=True,exist_ok=True)
        def screen(stage):
            for i,name in enumerate((first,second)):
                path=artifact/(stage+f"-output-{i}.png")
                subprocess.run(["grim","-o",name,str(path)],env=client_env,check=True,timeout=4)
                assert path.read_bytes().startswith(b"\x89PNG\r\n\x1a\n")
        screen("saved")
        # Existing window moves away and changes geometry. Cold app closes.
        stop_group(prior);wait_for(lambda:not find(NEW_APP),label="cold original closed")
        command(f"focus output {first}");command("workspace 12")
        anchor=start(ANCHOR);anchor_id=wait_for(lambda:find(ANCHOR),label="unrelated anchor")["con_id"]
        command(f"[con_id={anchor_id}] floating enable")
        command(f"[con_id={anchor_id}] resize set 250 px 190 px")
        command(f"[con_id={anchor_id}] move absolute position 600 px 350 px")
        command(f"focus output {second}");command("workspace 14")
        command(f"[con_id={existing_id}] move --no-auto-back-and-forth container to workspace 14")
        command(f"[con_id={existing_id}] resize set 290 px 210 px")
        command(f"output {second} position 1280 0")
        command(f"[con_id={existing_id}] move absolute position 1400 px 80 px")
        # Leave the real GTK launcher on the saved cold app's current output.
        command(f"focus output {second}");command("workspace 14")
        time.sleep(.3)
        old_anchor=exact(ANCHOR)
        screen("disturbed")
        def restore():
            result=subprocess.run([sys.executable,"-B","-I",str(ROOT/"services/time/MachineRestoreCheckpoint.py"),"restore",cid],
                                  env=client_env,capture_output=True,timeout=60,check=True)
            return json.loads(result.stdout)
        result=restore()
        print("ORDINARY_GEOMETRY_NATIVE_RESULT",json.dumps(result))
        pending=MoveJournal(suggested_path()).pending()
        if pending:
            print("ORDINARY_GEOMETRY_NATIVE_PENDING",json.dumps(pending))
            current=stable_geometry(read_runner=read)
            print("ORDINARY_GEOMETRY_NATIVE_CURRENT",json.dumps({w["app_id"]:{
                "workspace":w["workspace"],"output":w["output"],"rect":w["rect"],"floating":w["floating"]} for w in current["windows"]}))
        assert result["status"]=="complete" and result["geometry_counts"]=={"verified":2,"unavailable":0},result
        assert result["counts"]["opened"]==1 and result["counts"]["moved"]==1,result
        got=exact(APP);cold=exact(NEW_APP)
        assert got["rect"]==original[APP]["rect"] and got["workspace"]=="12" and got["output"]==first
        expected=dict(original[NEW_APP]["rect"]);expected["x"]+=256
        assert cold["rect"]==expected and cold["workspace"]=="13" and cold["output"]==second and cold["floating"]
        assert find(APP)["con_id"]==existing_id and find(NEW_APP)["con_id"]!=prior_id
        assert find(ANCHOR)["con_id"]==anchor_id and exact(ANCHOR)["rect"]==old_anchor["rect"]
        assert not MoveJournal(suggested_path()).pending()
        assert load(cid)["document"]==stored and load_geometry(cid)["geometry"]==geo
        # Explicit screenshot-only fixture navigation to both restored workspaces.
        command(f"focus output {first}");command("workspace 12")
        command(f"focus output {second}");command("workspace 13")
        screen("restored")
        again=restore();assert again["geometry_counts"]["verified"]==2 and again["counts"]["in_place"]==2,again
        assert len([w for w in windows() if w["app_id"]==NEW_APP])==1
        # Genuine duplicate app: never guess current identity or alter either.
        duplicate=start(APP)
        wait_for(lambda:len([w for w in windows() if w["app_id"]==APP])==2,label="duplicate")
        before_duplicate=sorted(tuple(sorted(w["rect"].items())) for w in stable_geometry(read_runner=read)["windows"] if w["app_id"]==APP)
        third=restore()
        after_duplicate=sorted(tuple(sorted(w["rect"].items())) for w in stable_geometry(read_runner=read)["windows"] if w["app_id"]==APP)
        assert before_duplicate==after_duplicate and third["counts"]["skipped"]==1,third
        print("MACHINE ORDINARY GEOMETRY NATIVE PASS // actual normal CLI / two outputs / exact existing and cold floating size and placement / translated monitor / unchanged unrelated / duplicate refusal")
    finally:
        for p in clients:
            stop_group(p)
        stop_group(compositor)
        clients_log.close()
        log.close()
