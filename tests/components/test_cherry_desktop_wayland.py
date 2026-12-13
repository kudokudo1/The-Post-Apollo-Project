#!/usr/bin/env python3
"""Actual Cherry desktop window, isolated headless Wayland, CI only."""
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


with tempfile.TemporaryDirectory(prefix="cherry-private-wayland-") as name:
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
    shutil.copyfile(ROOT / "tests/components/cherry-desktop-wayland-fixture.qml",
                    scene / "shell.qml")
    # Supply only the existing preference helper and a synthetic v2 record
    # in this test's private XDG tree. Never touch the operator's preferences.
    helper = "scripts/forest/ui_model_preferences.py"
    (scene / helper).parent.mkdir(parents=True)
    shutil.copyfile(ROOT / helper, scene / helper)
    # Same real seekable worker with only its physical output redirected to null.
    shutil.copyfile(ROOT / "scripts/hypervoice-seekable-read.py",
                    scene / "scripts/seekable-original.py")
    shutil.copyfile(ROOT / "tests/components/hypervoice-seekable-null-entry.py",
                    scene / "scripts/hypervoice-seekable-read.py")
    pref = work / "data/post-apollo/forest/ui-preferences/model-preferences-v1.json"
    pref.parent.mkdir(mode=0o700, parents=True)
    trees = {k: {"small": "", "big": "", "form": "AUTO", "reasoning": 0}
             for k in ("CHERRY", "MAPLE", "BRISTLECONE_PINE", "CEDAR", "MACINTOSH")}
    trees["CHERRY"]["spokenReplies"] = True
    original_pref = (json.dumps({"version": 2, "revision": 1, "trees": trees},
                                separators=(",", ":")) + "\n").encode()
    fd = os.open(pref, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    with os.fdopen(fd, "wb") as stream:
        stream.write(original_pref)
    config = work / "sway.conf"
    config.write_text("xwayland disable\noutput * mode 1366x768\n", encoding="utf-8")
    # Actual HyperVoiceService starts and reaps a real process. Substitute
    # only its audio output executable; never open an audio device in CI.
    bin_dir = work / "bin"
    bin_dir.mkdir(mode=0o700)
    reader_log = work / "local-reader.jsonl"
    reader = bin_dir / "espeak-ng"
    reader.write_text("""#!/usr/bin/python3
import json, os, signal, sys, time
signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))
if sys.argv[1:] == ["--stdout", "--stdin"]:
    os.execv("/usr/bin/espeak-ng", ["/usr/bin/espeak-ng", *sys.argv[1:]])
assert sys.argv[1:] == ["--stdin"]
text = sys.stdin.read()
with open(os.environ["CHERRY_READER_LOG"], "a", encoding="utf-8") as stream:
    stream.write(json.dumps(text) + "\\n")
time.sleep(4 if text == "Local reader stop phrase." else 0.3)
""", encoding="utf-8")
    reader.chmod(0o700)
    env = {
        "PATH": str(bin_dir) + ":" + os.environ.get("PATH", "/usr/bin:/bin"),
        "CHERRY_READER_LOG": str(reader_log),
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
        with qs_log.open("wb") as log:
            qs = subprocess.Popen(["quickshell", "--path", str(scene / "shell.qml"),
                "--no-color", "--log-rules", env["QT_LOGGING_RULES"]],
                env=env, cwd=work, stdin=subprocess.DEVNULL, stdout=log,
                stderr=subprocess.STDOUT, start_new_session=True)
            code = qs.wait(timeout=45)
        output = qs_log.read_text(errors="replace")
        if (code != 0 or output.count("CHERRY_DESKTOP_REAL_PREFERENCE_PASS") != 1
                or output.count("CHERRY_DESKTOP_WAYLAND_PASS") != 1
                or output.count("CHERRY_LOCAL_READER_PASS") != 1
                or output.count("CHERRY_CRT_TRANSPORT_PASS") != 1
                or output.count("CHERRY_CLEAR_REPLAY_PASS") != 1
                or any(s in output for s in ("CHERRY_DESKTOP_WAYLAND_FAIL",
                    "ReferenceError:", "TypeError:", "SyntaxError:",
                    "Failed to load configuration"))):
            raise AssertionError("CHERRY_DESKTOP_WAYLAND_INCOMPLETE")
        if [json.loads(line) for line in reader_log.read_text().splitlines()] != [
                "Local reader first phrase.", "Local reader stop phrase."]:
            raise AssertionError("LOCAL_READER_EXACT_STDIN_MISMATCH")
        if pref.read_bytes() != original_pref:
            raise AssertionError("DESKTOP_PREFERENCE_READ_WROTE_RECORD")
    finally:
        stop(qs)
        stop(compositor)
        for log in (sway_log, qs_log):
            if log.exists():
                print(log.name + "\n" + log.read_text(errors="replace"), flush=True)
