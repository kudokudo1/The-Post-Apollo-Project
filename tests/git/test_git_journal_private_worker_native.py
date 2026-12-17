#!/usr/bin/env python3
"""One directly supervised private worker with real GitService, no live journal."""
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import socket
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
PROBE_MEMORY = os.environ.get("POST_APOLLO_GIT_FIXTURE_MEMORY") == "1"
MOUNT = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}",
                  (ROOT / "widgets/GitW.qml").read_text())
assert MOUNT
FIXTURES = ROOT / "tests/git/fixtures"


def wait_until(proc, log, pattern, seconds=12):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        text = log.read_text()
        if match := re.search(pattern, text):
            return match
        assert proc.poll() is None, text
        time.sleep(.02)
    raise AssertionError(log.read_text())


def pss(pid):
    try:
        return int(re.search(r"^Pss:\s*(\d+) kB",
                             Path(f"/proc/{pid}/smaps_rollup").read_text(), re.M).group(1))
    except (OSError, AttributeError):
        return 0


def scenario(mode, fault="", action="pull"):
    with tempfile.TemporaryDirectory(prefix="gitw-private-owner-", dir="/tmp") as tmp:
        run = Path(tmp)
        scene = run / "scene"
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        for name in ("GitJournalPrivateWorkerClient.qml", "GitJournalPrivateWorkerNative.qml", "GitJournalPrivateReview.js"):
            shutil.copy2(FIXTURES / name, scene / name)
        desktop_name = "GitJournalPrivateWorkerPull.qml" if mode == "worker" else "GitJournalClientPullNative.qml"
        desktop_qml = (FIXTURES / desktop_name).read_text()
        mount = MOUNT.group()
        if mode == "worker":
            mount = mount.replace("GitJournalClient {", "GitJournalPrivateWorkerClient {", 1)
        else:
            # Allow time to seed a disposable baseline at the same launch point;
            # the source of the actual Git service and journal remains untouched.
            desktop_qml = desktop_qml.replace("interval: 40; repeat: true", "interval: 450; repeat: true")
            desktop_qml = desktop_qml.replace("    property bool done: false", """    property bool done: false
    property bool fixtureSettled: false
    Timer { id: settleObserved; interval: 2100; onTriggered: Qt.exit(0) }""")
            desktop_qml = desktop_qml.replace("            if (!harness.requested) {",
                                              "            if (harness.fixtureSettled) return;\n            if (!harness.requested) {")
            desktop_qml = desktop_qml.replace('console.warn("GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS");\n            Qt.exit(0);',
                                              'console.warn("GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS");\n            harness.fixtureSettled = true;\n            settleObserved.start();')
        assert desktop_qml.count("// EXACT_PRODUCTION_CLIENT") == 1
        (scene / "shell.qml").write_text(desktop_qml.replace("// EXACT_PRODUCTION_CLIENT", mount))
        local, author, remote = (run / x for x in ("local", "author", "remote.git"))
        env = {key:value for key,value in os.environ.items()
               if not key.startswith(("GIT_", "GH_", "GITHUB_"))
               and key not in ("WAYLAND_SOCKET", "SWAYSOCK", "DBUS_SESSION_BUS_ADDRESS")}
        for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
            path = run / key
            path.mkdir(mode=0o700)
            env[key] = str(path)
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
                   DISPLAY="", WAYLAND_DISPLAY="", POST_APOLLO_GIT_JOURNAL_DELTA="1",
                   GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="core.hooksPath", GIT_CONFIG_VALUE_0=os.devnull,
                   GIT_ALLOW_PROTOCOL="file", GIT_AUTHOR_NAME="Fixture",
                   GIT_COMMITTER_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.test",
                   GIT_COMMITTER_EMAIL="fixture@example.test", GIT_TERMINAL_PROMPT="0",
                   GITW_PRIVATE_FIXTURE_ROOT=str(run), GITW_PRIVATE_FIXTURE_REPO=str(local),
                   GITW_PRIVATE_FIXTURE_SOCKET=str(run / "private.sock"),
                   GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20),
                   GITW_PRIVATE_FIXTURE_TOKEN=secrets.token_hex(24),
                   GITW_PRIVATE_FIXTURE_FAULT=fault, GITW_PRIVATE_FIXTURE_ACTION=action,
                   GIT_JOURNAL_FIXTURE_REPO=str(local))

        def git(*args):
            return subprocess.check_output(["git", *map(str,args)], cwd=run, env=env, text=True).strip()

        git("init", "-q", "--bare", "-b", "main", remote)
        git("init", "-q", "-b", "main", author)
        git("-C", author, "commit", "-qm", "initial", "--allow-empty")
        git("-C", author, "push", "-q", remote, "main")
        old = git("-C", author, "rev-parse", "HEAD")
        git("clone", "-q", remote, local)
        git("-C", author, "commit", "-qm", "advance", "--allow-empty")
        git("-C", author, "push", "-q", remote, "main")
        if action == "track-checkout":
            git("-C", author, "push", "-q", remote, "HEAD:refs/heads/fixture-track")
        newest = git("-C", author, "rev-parse", "HEAD")
        if action == "push":
            # Borrow the new object from our generated remote, but keep
            # local main unchanged and push a different named local branch.
            git("-C", local, "fetch", "-q", "origin", "main")
            git("-C", local, "branch", "publish-source", "origin/main")
        count = 3072 if PROBE_MEMORY else 16
        refs = [{"ref": f"refs/remotes/origin/fixture-{i:04d}", "sha":old, "objectType":"commit"} for i in range(count)]
        snap = {"snapshotVersion":1, "repository":str(local), "refs":refs, "recoveryClass":"EVIDENCE_ONLY"}
        rows = [{"id":f"fixture-{i}", "status":"COMPLETE", "repository":str(local),
                 "kind":"CONTROL/PULL", "before":snap, "after":snap, "metadata":{}}
                for i in range(96 if PROBE_MEMORY else 8)]
        rows.append({"id":"protected-running", "status":"RUNNING", "repository":str(local),
                     "kind":"FIXTURE/DURABLE", "metadata":{"durableSession":True}})
        checkpoint = json.dumps({"schemaVersion":1,"entries":rows}, separators=(",",":"))
        if PROBE_MEMORY:
            print("PRIVATE_FIXTURE_CHECKPOINT_BYTES", mode, len(checkpoint), flush=True)

        def seed(data):
            assert data.is_relative_to(run)
            data.mkdir(parents=True, exist_ok=True)
            (data / "git-operation-journal.json").write_text(checkpoint)
            if fault == "write":
                (data / "git-operation-journal-delta.json").mkdir()

        def run_qml(name, log, settings):
            with log.open("w") as stream:
                return subprocess.Popen(["qs", "-p", str(scene/name), "--no-color"], cwd=scene,
                                        env=settings, stdout=stream, stderr=stream)

        def send_control(**fields):
            message = {"epoch":env["GITW_PRIVATE_FIXTURE_EPOCH"],
                       "token":env["GITW_PRIVATE_FIXTURE_TOKEN"], **fields}
            with socket.socket(socket.AF_UNIX) as conn:
                conn.settimeout(8)
                conn.connect(env["GITW_PRIVATE_FIXTURE_SOCKET"])
                conn.sendall((json.dumps(message) + "\n").encode())
                return conn.recv(32).strip()

        helper = desktop = None
        helper_log, desktop_log = run/"worker.log", run/"desktop.log"
        peak_front = peak_worker = combined = post_exit_front = inline_steady = 0
        before_seen = after_seen = retired = False
        try:
            if mode == "worker":
                storage = run/"private-data"
                storage.mkdir(mode=0o700)
                helper = run_qml("GitJournalPrivateWorkerNative.qml", helper_log,
                                 dict(env, XDG_DATA_HOME=str(storage)))
                data = Path(wait_until(helper, helper_log, r"PRIVATE_WRITER_DATA (.+)").group(1))
                assert data.is_relative_to(storage)
                seed(data)
                assert send_control(retire=True) == b"HOLD", helper_log.read_text()
            desktop = run_qml("shell.qml", desktop_log, env)
            if mode == "inline":
                data = Path(wait_until(desktop, desktop_log, r"GIT_JOURNAL_CLIENT_PULL_DATA (.+)").group(1))
                seed(data)
            started = time.monotonic()
            while desktop.poll() is None:
                assert time.monotonic() - started < 28
                front = pss(desktop.pid)
                private = pss(helper.pid) if helper and helper.poll() is None else 0
                peak_front = max(peak_front, front)
                peak_worker = max(peak_worker, private)
                combined = max(combined, front + private)
                screen = desktop_log.read_text()
                if mode == "inline" and front > 0 and "GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS" in screen:
                    inline_steady = front
                if helper and "PRIVATE_FRONTEND_SETTLED" in screen and not retired:
                    # Same process credentials and previously used ticket:
                    # the private server must reject replay before any write.
                    assert send_control(ticket={"requestId":1,"phase":"BEFORE","action":action,
                        "repository":str(local),"epoch":0,"operationId":""},
                        snapshot={"repository":str(local)}) == b""
                    assert send_control(retire=True) == b"RETIRED"
                    assert helper.wait(timeout=4) == 0 and not (run/"private.sock").exists()
                    retired = True
                    post_exit_front = pss(desktop.pid)
                if helper:
                    logs = helper_log.read_text()
                    before_seen |= "PRIVATE_WRITER_ACK BEFORE true" in logs
                    after_seen |= "PRIVATE_WRITER_ACK AFTER true" in logs
                time.sleep(.035)
            screen = desktop_log.read_text()
            assert desktop.returncode == 0, screen
            assert not any(s in screen for s in ("PRIVATE_WRITER_FIXTURE_FAIL", "TypeError:", "ReferenceError:")), screen
            if mode == "worker":
                assert "PRIVATE_WORKER_NATIVE_PASS" in screen, screen
                front_data = Path(re.search(r"PRIVATE_FRONTEND_DATA (.+)", screen).group(1))
                assert front_data.is_relative_to(run) and front_data != data
                assert not (front_data/"git-operation-journal.json").exists()
                assert not (front_data/"git-operation-journal-delta.json").exists()

            if fault not in ("timeout", "disconnect", "write", "handoff-loss"):
                assert git("-C", local, "rev-parse", "HEAD") == (old if action in ("fetch", "push") else newest)
                assert git("-C", local, "rev-parse", "origin/main") == newest
                if mode == "worker":
                    assert before_seen and after_seen and retired, helper_log.read_text()
                else:
                    assert "GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS" in screen
                sidecar = json.loads((data/"git-operation-journal-delta.json").read_text())
                if action == "push":
                    assert git("-C", remote, "rev-parse", "refs/heads/publish-target") == newest
                    assert git("-C", local, "rev-parse", "--abbrev-ref", "publish-source@{upstream}") == "origin/publish-target"
                if action == "track-checkout":
                    assert git("-C", local, "branch", "--show-current") == "fixture-track"
                    assert git("-C", local, "rev-parse", "--abbrev-ref", "@{upstream}") == "origin/fixture-track"
                    assert git("-C", local, "rev-parse", "main") == old
                if action in ("track-checkout", "push"):
                    base = json.loads((data/"git-operation-journal.json").read_text())
                    assert base["checkpointGeneration"] == sidecar["baseGeneration"] == 2
                    assert sidecar["records"] == []
                    record, = (r for r in base["entries"] if r["kind"] == "CONTROL/" + action.upper())
                else:
                    record, = sidecar["records"]
                assert record["status"] == "COMPLETE" and record["before"]["head"] == old
                assert record["kind"] == "CONTROL/" + action.upper()
                assert record["after"]["head"] == (old if action in ("fetch", "push") else newest)
                if action == "fetch":
                    assert record["before"]["snapshotProfile"] == record["after"]["snapshotProfile"] == "REFS_ONLY"
                    assert next(r["sha"] for r in record["before"]["refs"]
                                if r["ref"] == "refs/remotes/origin/main") == old
                    assert next(r["sha"] for r in record["after"]["refs"]
                                if r["ref"] == "refs/remotes/origin/main") == newest
            else:
                assert f"PRIVATE_FRONTEND_REFUSED {fault}" in screen, screen
                assert not after_seen and git("-C", local, "rev-parse", "HEAD") == old
                assert git("-C", local, "rev-parse", "origin/main") == (newest if action == "push" else old)
                if action == "push":
                    assert git("-C", remote, "for-each-ref", "--format=%(refname)", "refs/heads/publish-target") == ""
                if fault != "write":
                    sidecar = json.loads((data/"git-operation-journal-delta.json").read_text())
                    if action == "track-checkout":
                        assert git("-C", local, "branch", "-a", "--list", "*fixture-track") == ""
                    if action in ("track-checkout", "push"):
                        base = json.loads((data/"git-operation-journal.json").read_text())
                        assert base["checkpointGeneration"] == sidecar["baseGeneration"] == 1
                        assert sidecar["records"] == []
                        record, = (r for r in base["entries"] if r["kind"] == "CONTROL/" + action.upper())
                    else:
                        record, = sidecar["records"]
                    assert before_seen and record["status"] == "RUNNING"
                    assert record["kind"] == "CONTROL/" + action.upper()
                if fault == "timeout":
                    assert send_control(retire=True) == b"HOLD"
                if fault == "write":
                    assert not before_seen

            # No rollover was requested; either mode must retain the exact
            # synthetic checkpoint and preserve its protected RUNNING record.
            if action in ("track-checkout", "push"):
                protected, = (r for r in base["entries"] if r["id"] == "protected-running")
                assert protected["status"] == "RUNNING" and protected["metadata"]["durableSession"]
            else:
                assert (data/"git-operation-journal.json").read_text() == checkpoint
            print("PRIVATE_WRITER_SCENARIO_PASS", mode, action, fault or "happy",
                  f"frontPeakPssKiB={peak_front} helperPeakPssKiB={peak_worker} "
                  f"combinedPeakPssKiB={combined} frontAtExitPssKiB={post_exit_front} inlineSettledPssKiB={inline_steady}")
        except Exception:
            for path in (desktop_log, helper_log):
                if path.exists(): print(path.name, path.read_text(), end="")
            raise
        finally:
            for process in (desktop, helper):
                if process and process.poll() is None:
                    process.terminate()
                    process.wait(timeout=4)


if PROBE_MEMORY:
    scenario("inline")
    scenario("worker", "replay")
else:
    for fault in ("replay", "write", "disconnect", "handoff-loss", "timeout"):
        scenario("worker", fault)
    for action in ("fetch", "track-checkout", "push"):
        for fault in ("replay", "timeout"):
            scenario("worker", fault, action=action)
print("PRIVATE_WRITER_NATIVE_INTEGRATION_PASS")
