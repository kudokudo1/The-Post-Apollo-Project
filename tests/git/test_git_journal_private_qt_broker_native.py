#!/usr/bin/env python3
"""Native Process -> bounded broker -> inherited sole worker. Disposable only."""
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import signal
import socket
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"


def alive(pid):
    try:
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] not in ("Z", "X")
    except FileNotFoundError:
        return False


def await_state(condition, log, seconds=10):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if match := condition():
            return match
        time.sleep(.02)
    raise AssertionError(log.read_text())


for mode in ("clean", "wrong-session", "wrong-release", "qt-loss", "broker-loss", "child-loss"):
    with tempfile.TemporaryDirectory(prefix="gitw-private-owner-", dir="/tmp") as directory:
        root = Path(directory)
        scene = root / "scene"
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        for name in ("GitJournalPrivateReview.js", "GitJournalPrivateWorkerNative.qml",
                     "GitJournalPrivateQtBrokerNative.qml", "gitw_private_qt_broker.py", "gitw_private_custody.py", "gitw_bounded_terminal.py", "gitw_private_preparation.py"):
            shutil.copy2(ROOT / "tests/git/fixtures" / name, scene / name)
        env = {k:v for k,v in os.environ.items() if k not in ("WAYLAND_SOCKET", "SWAYSOCK", "DBUS_SESSION_BUS_ADDRESS")}
        for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
            (root / key).mkdir(mode=0o700)
            env[key] = str(root / key)
        repo = root / "local"
        repo.mkdir(mode=0o700)
        subprocess.run(["git", "init", "-q", str(repo)], cwd=root, env=dict(env, GIT_CONFIG_NOSYSTEM="1",
                       GIT_CONFIG_GLOBAL=os.devnull), check=True)
        (root / "private-data").mkdir(mode=0o700)
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="", WAYLAND_DISPLAY="",
                   XDG_DATA_HOME=str(root / "private-data"), GITW_PRIVATE_FIXTURE_ROOT=str(root),
                   GITW_PRIVATE_FIXTURE_REPO=str(repo), GITW_PRIVATE_FIXTURE_SOCKET=str(root / "private.sock"),
                   GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20), GITW_PRIVATE_FIXTURE_TOKEN=secrets.token_hex(24),
                   GITW_PRIVATE_BROKER_SESSION=secrets.token_hex(24), GITW_PRIVATE_BROKER_MODE=mode)
        log = root / "front.log"
        # A direct executable invocation cannot impersonate Qt merely by
        # possessing the fixture's session label and args.
        direct = subprocess.run(["/usr/bin/python3", "-I", "-B", str(scene / "gitw_private_qt_broker.py")],
                                env=env, cwd=scene, stdin=subprocess.DEVNULL, capture_output=True)
        assert direct.returncode == 65 and direct.stdout == b'{"type":"HELD","write":false}\n'
        with log.open("w") as stream:
            front = subprocess.Popen(["qs", "-p", str(scene / "GitJournalPrivateQtBrokerNative.qml"), "--no-color"],
                                     cwd=scene, env=env, stdout=stream, stderr=subprocess.STDOUT)
        broker = worker = 0
        try:
            if mode != "wrong-session":
                match = await_state(lambda: re.search(r"PRIVATE_QT_BROKER_ADMITTED (\d+) (\d+) (\d+) (\d+)",
                                                       log.read_text()), log)
                requester, broker, worker, startup_us = map(int, match.groups())
                assert requester == front.pid and len({broker, worker, requester}) == 3
                if mode == "qt-loss":
                    # Even possession of the generated private token cannot
                    # invoke a write or replay the one-shot challenge.
                    for payload in ({"ticket": {"phase": "BEFORE"}}, {"actor": secrets.token_hex(24)}):
                        with socket.socket(socket.AF_UNIX) as probe:
                            probe.settimeout(2)
                            probe.connect(env["GITW_PRIVATE_FIXTURE_SOCKET"])
                            auth = dict(epoch=env["GITW_PRIVATE_FIXTURE_EPOCH"], token=env["GITW_PRIVATE_FIXTURE_TOKEN"])
                            probe.sendall((json.dumps(dict(auth, **payload)) + "\n").encode())
                            assert probe.recv(256) == b""
                crash_pid = {"qt-loss": requester, "broker-loss": broker, "child-loss": worker}.get(mode)
                if crash_pid:
                    with os.fdopen(os.pidfd_open(crash_pid), "rb") as pinned:
                        signal.pidfd_send_signal(pinned.fileno(), signal.SIGKILL)
            front.wait(timeout=15)
            report = log.read_text()
            if mode == "qt-loss":
                assert front.returncode == -signal.SIGKILL
            else:
                assert front.returncode == 0 and f"PRIVATE_QT_BROKER_PASS {mode}" in report, report
            assert not any(error in report for error in ("PRIVATE_QT_BROKER_FAIL", "TypeError:", "ReferenceError:")), report
            if broker and worker:
                await_state(lambda: not alive(broker) and not alive(worker), log, seconds=5)
            assert (root / "held-intent.json").is_file() == (mode not in ("clean", "wrong-session"))
            assert not list((root / "private-data").rglob("git-operation-journal*")), "bootstrap must not read or create journal files"
            print(f"PRIVATE_QT_BROKER_NATIVE_PASS {mode}" + (f" startup_us={startup_us}" if broker else ""))
        finally:
            if front.poll() is None:
                front.kill()
                front.wait(timeout=5)
