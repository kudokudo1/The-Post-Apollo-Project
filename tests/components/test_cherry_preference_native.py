#!/usr/bin/env python3
"""Actual shared preferences save and restart on isolated Wayland, CI only."""
import os
import json
from pathlib import Path
import shutil
import signal
import subprocess
import tempfile
import time

if os.environ.get("CI") != "true" or os.environ.get("GITHUB_ACTIONS") != "true":
    raise SystemExit("CHERRY_DESKTOP_CI_ONLY")
if os.getuid() == 0 or not any(
        line.strip() == "NoNewPrivs:\t1"
        for line in Path("/proc/self/status").read_text().splitlines()):
    raise SystemExit("CHERRY_DESKTOP_UNPRIVILEGED_ONLY")
ROOT = Path(__file__).resolve().parents[2]


def stop(proc):
    if proc is None:
        return
    try:
        os.killpg(proc.pid, signal.SIGTERM)
    except ProcessLookupError:
        pass
    try:
        proc.wait(timeout=4)
    except subprocess.TimeoutExpired:
        os.killpg(proc.pid, signal.SIGKILL)
        proc.wait(timeout=4)


with tempfile.TemporaryDirectory(prefix="cherry-preference-wayland-") as name:
    work = Path(name)
    for folder in ("run", "home", "cache", "config", "data", "state", "scene"):
        (work / folder).mkdir(mode=0o700)
    # Same bounded unprivileged packaged-binary copy as the Forest host test.
    packaged = Path("/usr/bin/sway")
    sway = work / "sway-headless"
    shutil.copyfile(packaged, sway)
    sway.chmod(0o700)
    if (sway.read_bytes() != packaged.read_bytes()
            or "security.capability" in os.listxattr(sway)
            or sway.stat().st_mode & 0o6000):
        raise AssertionError("PRIVATE_SWAY_BINARY_MISMATCH_OR_PRIVILEGE")
    scene = work / "scene"
    for folder in ("components", "widgets", "services", "assets", "modules"):
        shutil.copytree(ROOT / folder, scene / folder)
    shutil.copyfile(ROOT / "tests/components/cherry-preference-native-fixture.qml",
                    scene / "shell.qml")
    helper = "scripts/forest/ui_model_preferences.py"
    (scene / helper).parent.mkdir(parents=True)
    shutil.copyfile(ROOT / helper, scene / helper)
    config = work / "sway.conf"
    config.write_text("xwayland disable\noutput * mode 1366x768\n", encoding="utf-8")
    env = {
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "LANG": "C.UTF-8", "HOME": str(work / "home"),
        "XDG_RUNTIME_DIR": str(work / "run"), "XDG_CONFIG_HOME": str(work / "config"),
        "XDG_CACHE_HOME": str(work / "cache"), "XDG_DATA_HOME": str(work / "data"),
        "XDG_STATE_HOME": str(work / "state"), "XDG_SESSION_TYPE": "wayland",
        "WLR_BACKENDS": "headless", "WLR_HEADLESS_OUTPUTS": "1",
        "WLR_RENDERER": "pixman", "WLR_LIBINPUT_NO_DEVICES": "1",
        "QT_QPA_PLATFORM": "wayland", "QT_QUICK_BACKEND": "software",
        "LIBGL_ALWAYS_SOFTWARE": "1",
        "QT_LOGGING_RULES": "qml.debug=true;qml.info=true;qml.warning=true;qml.critical=true",
    }
    compositor = qs = None
    sway_log = work / "sway.log"
    qs_log = work / "quickshell.log"
    try:
        with sway_log.open("wb") as log:
            compositor = subprocess.Popen([str(sway), "--config", str(config)],
                env=env, cwd=work, stdin=subprocess.DEVNULL, stdout=log,
                stderr=subprocess.STDOUT, start_new_session=True)
        for _ in range(100):
            sockets = [p for p in (work / "run").glob("wayland-*") if p.is_socket()]
            if compositor.poll() is not None:
                raise AssertionError("PRIVATE_SWAY_EXITED")
            if len(sockets) == 1:
                env["WAYLAND_DISPLAY"] = sockets[0].name
                break
            time.sleep(0.1)
        else:
            raise AssertionError("PRIVATE_WAYLAND_SOCKET_MISSING")
        pref = work / "data/post-apollo/forest/ui-preferences/model-preferences-v1.json"
        if pref.exists():
            raise AssertionError("unexpected initial preferences")
        for restore in (False, True):
            env["CHERRY_PREFERENCE_RESTORE"] = "1" if restore else "0"
            with qs_log.open("ab") as log:
                qs = subprocess.Popen(["quickshell", "--path", str(scene / "shell.qml"),
                    "--no-color", "--log-rules", env["QT_LOGGING_RULES"]],
                    env=env, cwd=work, stdin=subprocess.DEVNULL, stdout=log,
                    stderr=subprocess.STDOUT, start_new_session=True)
                code = qs.wait(timeout=30)
            output = qs_log.read_text(errors="replace")
            marker = "CHERRY_NATIVE_PREFERENCE_RESTORE_PASS" if restore else "CHERRY_NATIVE_PREFERENCE_SAVE_PASS"
            if (code != 0 or output.count(marker) != 1
                    or any(s in output for s in ("CHERRY_NATIVE_PREFERENCE_FAIL",
                        "ReferenceError:", "TypeError:", "SyntaxError:", "Failed to load configuration"))):
                raise AssertionError("CHERRY_NATIVE_PREFERENCE_INCOMPLETE")
            raw = pref.read_bytes()
            record = json.loads(raw)
            if record["version"] != 2 or record["trees"]["CHERRY"]["spokenReplies"] is not True or record["revision"] != 1 or record["trees"]["CHERRY"]["form"] != "BIG" or record["trees"]["CHERRY"]["reasoning"] != 2 or record["trees"]["MAPLE"]["reasoning"] != 3:
                raise AssertionError("CHERRY_NATIVE_PREFERENCE_WRONG_RECORD")
            if restore:
                if raw != saved:
                    raise AssertionError("RESTORE_WROTE_PREFERENCES")
            else:
                saved = raw
    finally:
        stop(qs)
        stop(compositor)
        for log in (sway_log, qs_log):
            if log.exists():
                print(log.name + "\n" + log.read_text(errors="replace"), flush=True)
