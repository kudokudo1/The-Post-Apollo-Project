#!/usr/bin/env python3
"""Start or reconnect to a fixed, dedicated player outside QuickShell's lifetime."""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import time

from hifi_owner_identity import birth_ticks
from media_controller_cli import send
from media_controller_server import default_socket


MEDIA = Path(__file__).resolve().parent
PROFILES = {
    "library": ("post-apollo-hifi-library", "owned-hifi.sock", "dedicated_hifi_owner.py", "local-mpd"),
    "radio": ("post-apollo-hifi-deck-radio", "owned-deck-radio.sock", "dedicated_deck_radio_owner.py", "radio-browser"),
}
SINK = re.compile(r"[A-Za-z0-9_.-]{1,128}")


def runtime():
    root = default_socket().parent.parent
    st = root.lstat()
    if (not root.is_absolute() or root.resolve() != root or not stat.S_ISDIR(st.st_mode)
            or st.st_uid != os.getuid() or st.st_mode & 0o077):
        raise RuntimeError("Dedicated players require the private user runtime")
    return root


def status_of(unit):
    reply = subprocess.run(["/usr/bin/systemctl", "--user", "show", unit,
                            "--property=MainPID", "--property=ActiveState"],
                           text=True, capture_output=True, timeout=3)
    return dict(line.split("=", 1) for line in reply.stdout.splitlines() if "=" in line)


def process_command(pid):
    path = Path(f"/proc/{pid}")
    if path.stat().st_uid != os.getuid():
        raise RuntimeError("Dedicated player belongs to a different user")
    return (path / "cmdline").read_bytes().rstrip(b"\0").decode().split("\0")


def inspect(role):
    name, filename, script, source = PROFILES[role]
    endpoint = runtime() / "post-apollo-media" / filename
    unit = name + ".service"
    state = status_of(unit)
    pid = int(state.get("MainPID") or "0")
    if pid <= 1:
        if os.path.lexists(endpoint):
            return {"state": "existing-unverified", "message": "Existing player untouched; not the managed player"}
        return {"state": "idle", "message": "Dedicated player not started"}
    if state.get("ActiveState") not in ("active", "activating"):
        return {"state": "starting", "message": "Waiting for dedicated player"}
    command = process_command(pid)
    if (len(command) < 4 or command[:4] != ["/usr/bin/python3", "-B", str(MEDIA / script), "--run"]
            or "--guarded-deck-radio" in command):
        return {"state": "existing-unverified", "message": "Managed unit does not match the expected player"}
    if not os.path.lexists(endpoint):
        return {"state": "starting", "message": "Waiting for dedicated player socket"}
    socket_info = endpoint.lstat()
    if not stat.S_ISSOCK(socket_info.st_mode) or socket_info.st_uid != os.getuid() or socket_info.st_mode & 0o077:
        return {"state": "existing-unverified", "message": "Dedicated socket is not private and owned"}
    token = f"{pid}:{birth_ticks(pid)}"
    try:
        answer = send(endpoint, "sources", owner_peer=token)
    except (ConnectionRefusedError, FileNotFoundError):
        return {"state": "starting", "message": "Waiting for dedicated player socket"}
    except RuntimeError:
        return {"state": "existing-unverified", "message": "The socket is not owned by this managed player"}
    if not answer.get("ok") or [item.get("id") for item in answer["result"]["sources"]] != [source]:
        return {"state": "existing-unverified", "message": "Dedicated player advertises an unexpected profile"}
    if status_of(unit).get("MainPID") != str(pid):
        return {"state": "starting", "message": "Player identity changed while connecting"}
    return {"state": "ready", "peer": token, "message": "Dedicated player ready"}


def ensure(role, sink, serial, folder=None):
    if not SINK.fullmatch(sink or "") or type(serial) is not int or serial <= 0:
        raise RuntimeError("Choose a verified audio output before starting")
    if role == "library":
        if not folder:
            raise RuntimeError("Choose a Library folder before starting")
        directory = Path(folder).resolve(strict=True)
        if not directory.is_dir() or directory in (Path("/"), Path.home().resolve()):
            raise RuntimeError("Choose a music subfolder")
    elif folder:
        raise RuntimeError("Radio does not accept a Library folder")
    current = inspect(role)
    if current["state"] in ("ready", "existing-unverified"):
        return current
    name, _, script, _ = PROFILES[role]
    if current["state"] == "idle":
        command = ["/usr/bin/systemd-run", "--user", "--quiet", "--collect", f"--unit={name}",
                   "--property=Type=exec", "--property=KillMode=mixed",
                   f"--setenv=XDG_RUNTIME_DIR={runtime()}",
                   "/usr/bin/python3", "-B", str(MEDIA / script),
                   "--run", "--sink-node", sink, "--sink-serial", str(serial)]
        if role == "library":
            command.extend(["--music-directory", str(directory)])
        result = subprocess.run(command, text=True, capture_output=True, timeout=5)
        if result.returncode and inspect(role)["state"] == "idle":
            return {"state": "unavailable", "message": "Could not start the dedicated player"}
    until = time.monotonic() + 6
    while time.monotonic() < until:
        current = inspect(role)
        if current["state"] in ("ready", "existing-unverified"):
            return current
        time.sleep(0.10)
    return {"state": "unavailable", "message": "Dedicated player did not become ready"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("probe", "ensure"))
    parser.add_argument("role", choices=PROFILES)
    parser.add_argument("--sink")
    parser.add_argument("--serial", type=int)
    parser.add_argument("--folder")
    args = parser.parse_args()
    try:
        result = (inspect(args.role) if args.action == "probe"
                  else ensure(args.role, args.sink, args.serial, args.folder))
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        result = {"state": "unavailable",
                  "message": str(error) if type(error) is RuntimeError else "Dedicated player could not be verified"}
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
