#!/usr/bin/env python3
"""Same native GitService, inline or admitted broker, generated local file:// Pull."""
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
assert os.environ.get("GIT_ALLOW_PROTOCOL", "file") == "file"
MOUNT = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}",
                  (ROOT / "widgets/GitW.qml").read_text()).group()
FIX = ROOT / "tests/git/fixtures"


def wait_match(log, pattern, proc):
    end = time.monotonic() + 12
    while time.monotonic() < end:
        text = log.read_text()
        if match := re.search(pattern, text):
            return match
        assert proc.poll() is None, text
        time.sleep(.015)
    raise AssertionError(log.read_text())


def scenario(mode, fault="", verify="full", shape="canonical"):
    with tempfile.TemporaryDirectory(prefix="gitw-private-owner-", dir="/tmp") as directory:
        root = Path(directory)
        scene = root / "scene"
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        for name in ("GitJournalPrivateReview.js", "GitJournalPrivateWorkerNative.qml", "GitJournalBrokerPullFixture.qml",
                     "gitw_private_qt_broker.py", "gitw_private_custody.py", "gitw_bounded_terminal.py"):
            shutil.copy2(FIX / name, scene / name)
        mount = MOUNT if mode == "inline" else MOUNT.replace("GitJournalClient {", "GitJournalBrokerPullFixture {", 1)
        (scene / "shell.qml").write_text((FIX / "GitBrokerPullLatencyNative.qml").read_text()
                                         .replace("// EXACT_PRODUCTION_CLIENT", mount))
        local, author, remote = (root / name for name in ("local", "author", "remote.git"))
        env = {k:v for k,v in os.environ.items() if not k.startswith(("GIT_", "GH_", "GITHUB_"))
               and k not in ("WAYLAND_SOCKET", "SWAYSOCK", "DBUS_SESSION_BUS_ADDRESS")}
        for name in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "XDG_DATA_HOME"):
            dest = root / name
            dest.mkdir(mode=0o700)
            env[name] = str(dest)
        for folder in ("private-data",):
            (root / folder).mkdir(mode=0o700)
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="", WAYLAND_DISPLAY="",
                   POST_APOLLO_GIT_JOURNAL_DELTA="1", GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="core.hooksPath", GIT_CONFIG_VALUE_0=os.devnull,
                   GIT_ALLOW_PROTOCOL="file", GIT_AUTHOR_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.test",
                   GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.test", GIT_TERMINAL_PROMPT="0",
                   GITW_PRIVATE_FIXTURE_ROOT=str(root), GITW_PRIVATE_FIXTURE_REPO=str(local),
                   GITW_PRIVATE_FIXTURE_SOCKET=str(root / "private.sock"),
                   GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20), GITW_PRIVATE_FIXTURE_TOKEN=secrets.token_hex(24),
                   GITW_PRIVATE_BROKER_SESSION=secrets.token_hex(24), GITW_PRIVATE_BENCH_MODE=mode,
                   GITW_PRIVATE_BENCH_GO=str(root / "go"), GITW_PRIVATE_QT_BROKER_PULL="1",
                   GITW_PRIVATE_BROKER_PULL_FAULT=fault, GITW_PRIVATE_BROKER_VERIFY=verify)

        def git(*args):
            return subprocess.check_output(["git", *map(str, args)], cwd=root, env=env, text=True).strip()

        git("init", "-q", "--bare", "-b", "main", remote)
        git("init", "-q", "-b", "main", author)
        git("-C", author, "commit", "-qm", "base", "--allow-empty")
        git("-C", author, "push", "-q", remote, "main")
        git("clone", "-q", remote, local)
        old = git("-C", local, "rev-parse", "HEAD")
        git("-C", author, "commit", "-qm", "advance", "--allow-empty")
        git("-C", author, "push", "-q", remote, "main")
        new = git("-C", author, "rev-parse", "HEAD")

        refs = [{"ref": f"refs/remotes/origin/fixture-{i:04d}", "sha":old, "objectType":"commit"} for i in range(3072)]
        snapshot = {"snapshotVersion":1, "repository":str(local), "head":old, "refs":refs, "recoveryClass":"EVIDENCE_ONLY"}
        entries = [{"id":f"prior-{i}", "status":"COMPLETE", "repository":str(local),
                    "kind":"CONTROL/PULL", "before":snapshot, "after":snapshot, "metadata":{}} for i in range(72 if not fault else 2)]
        entries.append({"id":"protected-running", "status":"RUNNING", "repository":str(local),
                        "kind":"FIXTURE/DURABLE", "metadata":{"durableSession":True}})
        raw = json.dumps({"schemaVersion":1, "checkpointGeneration":7, "entries":entries}, separators=(",", ":")).encode()
        if shape == "legacy":
            raw = b" " + raw
        assert fault or 45_000_000 <= len(raw) <= 60_000_000
        log = root / "front.log"
        with log.open("w") as stream:
            front = subprocess.Popen(["qs", "-p", str(scene / "shell.qml"), "--no-color"],
                                     cwd=scene, env=env, stdout=stream, stderr=subprocess.STDOUT)
        try:
            frontdata = Path(wait_match(log, r"BROKER_PULL_FRONT_DATA (.+)", front).group(1))
            if mode == "inline":
                data = frontdata
            else:
                wait_match(log, r"BROKER_PULL_ADMITTED (\d+) (\d+)", front)
                data = Path(wait_match(root / "broker-owned-worker.log", r"PRIVATE_WRITER_DATA (.+)", front).group(1))
                assert data.is_relative_to(root / "private-data") and data != frontdata
            data.mkdir(parents=True, exist_ok=True)
            base, delta = (data / name for name in ("git-operation-journal.json", "git-operation-journal-delta.json"))
            base.write_bytes(raw)
            if fault == "write":
                delta.mkdir()
            else:
                seed_delta = [dict(entries[0], id=f"existing-delta-{i}", before=None, after=None)
                              for i in range(47)] if shape == "rollover" else []
                delta.write_text(json.dumps({"deltaVersion":1,"baseGeneration":7,"records":seed_delta}))
            (root / "go").write_text("ready")
            front.wait(timeout=23)
            output = log.read_text()
            assert front.returncode == 0 and not any(t in output for t in ("BROKER_PULL_FAIL", "TypeError:", "ReferenceError:")), output
            newest = old if fault else new
            assert git("-C", local, "rev-parse", "HEAD") == newest
            assert git("-C", local, "rev-parse", "origin/main") == newest
            if mode == "broker":
                assert not list(frontdata.glob("git-operation-journal*")), "no second, inline frontend writer"
                assert (root / "held-intent.json").is_file() == bool(fault)
                assert (root / "held-pull.json").is_file() == bool(fault)
            after = json.loads(base.read_bytes())
            protected, = (e for e in after["entries"] if e["id"] == "protected-running")
            assert protected["status"] == "RUNNING" and protected["metadata"]["durableSession"]
            rows = json.loads(delta.read_bytes())["records"] if delta.is_file() else []
            if fault == "write":
                assert not rows
            else:
                if mode == "broker" and shape == "rollover":
                    replay = {item["id"]: item for item in after["entries"]}
                    replay.update({item["id"]: item for item in rows})
                    record, = (r for r in replay.values()
                               if r.get("metadata", {}).get("custodySession") == env["GITW_PRIVATE_FIXTURE_EPOCH"])
                    assert after["checkpointGeneration"] > 7
                else:
                    record, = rows
                assert record["status"] == ("RUNNING" if fault else "COMPLETE")
                assert record["before"]["head"] == old
                if not fault:
                    assert record["after"]["head"] == new
            peak_gap, wall, heartbeats = map(int, re.search(r"BROKER_PULL_STATS (\d+) (\d+) (\d+)", output).groups())
            print(f"BROKER_PULL_PAIRED_PASS {mode} {fault or 'ok'} {verify} {shape} {len(raw)=} max_gap_ms={peak_gap} wall_ms={wall} pulses={heartbeats}", flush=True)
            print(" ".join(re.findall(r"BROKER_PULL_RECEIPT \w+ \w+ \d+", output)), flush=True)
            if mode == "broker" and not fault:
                phases = re.findall(r"BROKER_PULL_PHASE (\w+) (\d+) (\d+) (\d+) (\w+)", output)
                assert [row[0] for row in phases] == ["BEFORE", "AFTER"]
                assert phases[-1][-1] == ("bounded" if verify == "bounded" and shape == "canonical" else "full"), output
                print(f"BROKER_PULL_PHASE_US {phases}", flush=True)
        finally:
            if front.poll() is None:
                front.kill()
                front.wait(timeout=5)


if os.environ.get("POST_APOLLO_BOUNDED_TERMINAL_ABBA") == "1":
    for verify in ("full", "bounded", "bounded", "full"):
        scenario("broker", verify=verify)
    for shape in ("legacy", "rollover"):
        scenario("broker", verify="bounded", shape=shape)
else:
    sequence = ("inline", "broker", "broker", "inline") if os.environ.get("POST_APOLLO_BROKER_REPEAT_PAIR") == "1" else ("inline", "broker")
    for branch in sequence:
        scenario(branch)
    scenario("broker", verify="bounded")
    for fault in ("write", "lost-before"):
        scenario("broker", fault)
        scenario("broker", fault, verify="bounded")
