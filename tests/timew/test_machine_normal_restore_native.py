#!/usr/bin/env python3
"""Normal Restore: real Sway IPC integration, confined to a fresh CI-only headless session.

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
from MachineMoveJournal import MoveJournal
from MachineCheckpointStore import save, load
from MachineMoveApproval import MoveApprovalGate
from MachineWindowMovePilot import MoveRefused, execute_one, preview_one
from MachineMoveApply import apply_one, ApplyError
from MachineWindowResolver import _walk_live

APP = "machine-ci-window"
NEW_APP = "machine-ci-relaunch"
ANCHOR = "machine-ci-anchor"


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


with tempfile.TemporaryDirectory(prefix="machine-normal-restore-") as tmp:
    base = Path(tmp)
    runtime = base / "runtime"
    runtime.mkdir(mode=0o700)
    conf = base / "sway.conf"
    conf.write_text(
        "xwayland disable\n"
        "default_border none\n"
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
        "WLR_HEADLESS_OUTPUTS": "1",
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
        active = wait_for(lambda: next((x for x in get("get_outputs")
                                        if x.get("active")), None))
        clients.append(subprocess.Popen(
            ["foot", "--app-id=" + APP, "sleep", "90"], env=client_env,
            stdin=subprocess.DEVNULL, stdout=clients_log, stderr=subprocess.STDOUT,
            start_new_session=True))
        def windows():
            return _walk_live(get("get_tree"))
        old_window = wait_for(lambda: next((w for w in windows()
                                            if w["app_id"] == APP), None))
        assert old_window["workspace"] == "1"
        data = Path(client_env["XDG_DATA_HOME"])
        applications = data / "applications"
        applications.mkdir(parents=True)
        (applications / (NEW_APP + ".desktop")).write_text(
            "[Desktop Entry]\nType=Application\nName=Disposable restore fixture\n"
            "Exec=foot --app-id=" + NEW_APP + " sleep 90\nTerminal=false\n")
        # The production store and launcher's actual desktop ID, not injected adapters.
        os.environ["XDG_DATA_HOME"] = str(data)
        stored = {
            "schema_version": 1, "kind": "sway-layout-selection-preview",
            "preview_only": True, "label": "NORMAL RESTORE TEST",
            "captured_at_utc": "2026-10-24T12:00:00+00:00",
            "outputs": [{"connector": active["name"], "rect": active["rect"]}],
            "workspaces": [{"name": str(n), "output": active["name"]}
                           for n in (2, 3)],
            "windows": [{"app_id": APP, "workspace": "2", "floating": False},
                        {"app_id": NEW_APP, "workspace": "3", "floating": False}],
        }
        cid = save(stored)["checkpoint"]["id"]
        assert not {"2", "3"} & {w["name"] for w in get("get_workspaces")}
        def restore():
            result = subprocess.run(
                [sys.executable, "-B", "-I",
                 str(ROOT / "services/time/MachineRestoreCheckpoint.py"), "restore", cid],
                env=client_env, capture_output=True, timeout=40, check=True)
            return json.loads(result.stdout)
        result = restore()
        assert result["status"] == "complete", result
        assert result["counts"] == {"moved": 1, "opened": 1, "in_place": 0,
                                    "pending": 0, "skipped": 0}, result
        got = {w["app_id"]: w["workspace"] for w in windows()}
        assert got[APP] == "2" and got[NEW_APP] == "3", got
        assert all(w["output"] == active["name"] for w in get("get_workspaces")
                   if w["name"] in ("2", "3"))
        assert load(cid)["document"] == stored
        journal = MoveJournal(data / "post-apollo/machine/move-operations.db")
        assert not journal.pending()
        again = restore()
        assert again["counts"]["in_place"] == 2 and again["counts"]["opened"] == 0
        assert len([w for w in windows() if w["app_id"] == NEW_APP]) == 1
        print("MACHINE NORMAL RESTORE: REAL CLI, MISSING WORKSPACES, APP LAUNCH, MONITOR, NO DUPLICATE PASS")
    finally:
        for p in clients:
            stop_group(p)
        stop_group(compositor)
        clients_log.close()
        log.close()
