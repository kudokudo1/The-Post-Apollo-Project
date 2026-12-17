#!/usr/bin/env python3
"""Same native GitService, inline or admitted broker, generated local file:// Pull."""
import hashlib
import json
import os
from pathlib import Path
import re
import select
import secrets
import shutil
import signal
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
assert os.environ.get("GIT_ALLOW_PROTOCOL", "file") == "file"
MOUNT = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}",
                  (ROOT / "widgets/GitW.qml").read_text()).group()
FIX = ROOT / "tests/git/fixtures"
REALISTIC = os.environ.get("GITW_FIXTURE_REALISTIC") == "1"
PREPARED = os.environ.get("GITW_FIXTURE_PREPARED_PULL") == "1"
PROJECTED = os.environ.get("GITW_FIXTURE_PROJECTED_PULL") == "1"

def pss_kib(pid):
    try:
        return int(re.search(r"^Pss:\s+(\d+) kB", Path(f"/proc/{pid}/smaps_rollup").read_text(), re.M).group(1))
    except (OSError, AttributeError):
        return 0

def checksum(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()

def stream_fixture(path, sample, protected, count):
    row = json.dumps(sample, separators=(",", ":")).encode()
    with path.open("wb") as file:
        file.write(b'{"schemaVersion":1,"checkpointGeneration":7,"entries":[')
        file.write(json.dumps(protected, separators=(",", ":")).encode())
        for index in range(count):
            file.write(b"," + row.replace(b'"ROW_ID"', f'"prior-{index}"'.encode(), 1))
        file.write(b"]}")
    return path.stat().st_size

def observe_processes(front, worker, broker, log, settled_go):
    peak_front = peak_worker = peak_total = settled_front = 0
    saw_worker = worker is not None
    deadline = time.monotonic() + (61 if REALISTIC else 24)
    extra = [os.pidfd_open(pid) for pid in (worker, broker) if pid]
    poll_owners = select.poll()
    for fd in extra:
        poll_owners.register(fd, select.POLLIN)
    try:
        while front.poll() is None:
            front_pss = pss_kib(front.pid)
            worker_pss = pss_kib(worker) if worker else 0
            broker_pss = pss_kib(broker) if broker else 0
            total = front_pss + worker_pss + broker_pss
            peak_front = max(peak_front, front_pss)
            peak_worker = max(peak_worker, worker_pss)
            peak_total = max(peak_total, total)
            if (not settled_front and front_pss and "BROKER_PULL_SETTLED_READY" in log.read_text()
                    and len(poll_owners.poll(0)) == len(extra)):
                settled_front = front_pss
                settled_go.write_text("sample recorded")
            if total > 7 * 1024 * 1024 or time.monotonic() > deadline:
                for fd in extra:
                    try:
                        signal.pidfd_send_signal(fd, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                front.kill()
                raise AssertionError(f"disposable PSS/deadline budget exceeded ({total} KiB)")
            time.sleep(.035)
    finally:
        for fd in extra:
            os.close(fd)
    return (peak_front, peak_worker, peak_total, settled_front, saw_worker and pss_kib(worker) == 0)


def wait_match(log, pattern, proc):
    end = time.monotonic() + 12
    while time.monotonic() < end:
        text = log.read_text()
        if match := re.search(pattern, text):
            return match
        assert proc.poll() is None, text
        time.sleep(.015)
    raise AssertionError(log.read_text())


def scenario(mode, fault="", verify="full", shape="canonical", prep_fault=""):
    with tempfile.TemporaryDirectory(prefix="gitw-private-owner-", dir="/tmp") as directory:
        root = Path(directory)
        scene = root / "scene"
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        for name in ("GitJournalPrivateReview.js", "GitJournalPrivateWorkerNative.qml", "GitJournalBrokerPullFixture.qml",
                     "gitw_private_qt_broker.py", "gitw_private_custody.py", "gitw_bounded_terminal.py", "gitw_private_preparation.py"):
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
                   GIT_AUTHOR_DATE="2026-01-01T12:00:00Z", GIT_COMMITTER_DATE="2026-01-01T12:00:00Z",
                   GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.test", GIT_TERMINAL_PROMPT="0",
                   GITW_PRIVATE_FIXTURE_ROOT=str(root), GITW_PRIVATE_FIXTURE_REPO=str(local),
                   GITW_PRIVATE_FIXTURE_SOCKET=str(root / "private.sock"),
                   GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20), GITW_PRIVATE_FIXTURE_TOKEN=secrets.token_hex(24),
                   GITW_PRIVATE_BROKER_SESSION=secrets.token_hex(24), GITW_PRIVATE_BENCH_MODE=mode,
                   GITW_PRIVATE_BENCH_GO=str(root / "go"), GITW_REALISTIC_SETTLED_SAMPLE_GO=str(root / "settled-go"),
                   GITW_PRIVATE_QT_BROKER_PULL="1",
                   GITW_PRIVATE_BROKER_PULL_FAULT=fault, GITW_PRIVATE_BROKER_VERIFY=verify, GITW_PREPARATION_FAULT=prep_fault)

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

        refs = [{"ref": f"refs/remotes/origin/fixture-{i:04d}", "sha":old, "objectType":"commit"} for i in range(4352 if REALISTIC else 3072)]
        snapshot = {"snapshotVersion":1, "repository":str(local), "head":old, "refs":refs, "recoveryClass":"EVIDENCE_ONLY"}
        entries = [{"id":f"prior-{i}", "status":"COMPLETE", "repository":str(local),
                    "kind":"CONTROL/PULL", "before":snapshot, "after":snapshot, "metadata":{}} for i in range(72 if not fault else 2)]
        entries.append({"id":"protected-running", "status":"RUNNING", "repository":str(local),
                        "kind":"FIXTURE/DURABLE", "metadata":{"durableSession":True}})
        raw = None if REALISTIC else json.dumps({"schemaVersion":1, "checkpointGeneration":7, "entries":entries}, separators=(",", ":")).encode()
        if shape == "legacy":
            raw = b" " + raw
        assert REALISTIC or fault or 45_000_000 <= len(raw) <= 60_000_000
        worker = broker = None
        if REALISTIC:
            # Finish synthetic I/O before opening the broker's admission clock.
            # This is cold decoded-state measurement, not cold page-cache I/O.
            generated = root / "streamed-fixture.json"
            size = stream_fixture(generated, dict(entries[0], id="ROW_ID"), entries[-1], 482)
            assert 448 * 1024 * 1024 <= size <= 464 * 1024 * 1024, size
            initial = checksum(generated)
            selected_fixture = dict(entries[0], id="prior-0")
        log = root / "front.log"
        with log.open("w") as stream:
            front = subprocess.Popen(["qs", "-p", str(scene / "shell.qml"), "--no-color"],
                                     cwd=scene, env=env, stdout=stream, stderr=subprocess.STDOUT)
        try:
            frontdata = Path(wait_match(log, r"BROKER_PULL_FRONT_DATA (.+)", front).group(1))
            if mode == "inline":
                data = frontdata
            else:
                admission = wait_match(log, r"BROKER_PULL_ADMITTED (\d+) (\d+) (\d+)", front)
                worker, _, broker = map(int, admission.groups())
                data = Path(wait_match(root / "broker-owned-worker.log", r"PRIVATE_WRITER_DATA (.+)", front).group(1))
                assert data.is_relative_to(root / "private-data") and data != frontdata
            data.mkdir(parents=True, exist_ok=True)
            base, delta = (data / name for name in ("git-operation-journal.json", "git-operation-journal-delta.json"))
            if REALISTIC:
                generated.replace(base)
            else:
                size = len(raw)
                base.write_bytes(raw)
                selected_fixture = entries[0]
            if fault == "write":
                delta.mkdir()
            else:
                seed_delta = [dict(entries[0], id=f"existing-delta-{i}", before=None, after=None)
                              for i in range(47)] if shape == "rollover" else []
                delta.write_text(json.dumps({"deltaVersion":1,"baseGeneration":6 if prep_fault == "invalid" else 7,"records":seed_delta}))
            if prep_fault:
                byte_proof = (checksum(base), checksum(delta))
            (root / "go").write_text("ready")
            stats = observe_processes(front, worker, broker, log, root / "settled-go") if REALISTIC else None
            front.wait(timeout=23)
            output = log.read_text()
            if stats is not None:
                print(f"REALISTIC_RAW_PSS {mode} {stats}", flush=True)
            assert front.returncode == 0 and not any(t in output for t in ("BROKER_PULL_FAIL", "TypeError:", "ReferenceError:")), output
            prep_held = "BROKER_PULL_OUTCOME PREP_HELD" in output
            before_held = "BROKER_PULL_OUTCOME HELD" in output
            after_held = "BROKER_PULL_OUTCOME AFTER_HELD" in output
            held = prep_held or before_held or after_held
            newest = old if prep_held or before_held else new
            assert git("-C", local, "rev-parse", "HEAD") == newest
            assert git("-C", local, "rev-parse", "origin/main") == newest
            if mode == "broker":
                assert not list(frontdata.glob("git-operation-journal*")), "no second, inline frontend writer"
                assert (root / "held-intent.json").is_file() == held
                assert (root / "held-pull.json").is_file() == (held and not prep_held)
            if REALISTIC:
                assert checksum(base) == initial, "managed base and protected RUNNING must remain byte-identical"
            else:
                after = json.loads(base.read_bytes())
                protected, = (e for e in after["entries"] if e["id"] == "protected-running")
                assert protected["status"] == "RUNNING" and protected["metadata"]["durableSession"]
            rows = json.loads(delta.read_bytes())["records"] if delta.is_file() else []
            if fault in ("write","write-after-prep") or prep_held or (REALISTIC and held and not rows):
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
                assert record["status"] in (("RUNNING", "COMPLETE") if after_held
                                             else ("RUNNING",) if before_held else ("COMPLETE",))
                assert record["before"]["head"] == old
                if record["status"] == "COMPLETE":
                    assert record["after"]["head"] == new
            peak_gap, wall, heartbeats = map(int, re.search(r"BROKER_PULL_STATS (\d+) (\d+) (\d+)", output).groups())
            print(f"BROKER_PULL_PAIRED_PASS {mode} {fault or 'ok'} {verify} {shape} checkpoint_bytes={size} max_gap_ms={peak_gap} wall_ms={wall} pulses={heartbeats}", flush=True)
            print(" ".join(re.findall(r"BROKER_PULL_RECEIPT \w+ \w+ \d+", output)), flush=True)
            if PREPARED and mode == "broker":
                if prep_fault:
                    assert (checksum(base), checksum(delta)) == byte_proof
                    assert prep_held and not any(key in output for key in ("BROKER_PULL_DURABLE_CLOCK","BROKER_PULL_RECEIPT"))
                    print(f"PREPARATION_REFUSED {prep_fault}", flush=True)
                elif not prep_held:
                    measured = re.search(r"BROKER_PULL_PREPARED (\d+) (\d+)", output)
                    dispatch = re.search(r"BROKER_PULL_DURABLE_CLOCK (\d+)", output)
                    assert measured and dispatch
                    print(f"PREPARATION_TIMING owner_and_witness_us={measured[1]} generation={measured[2]} durable_front_ms={dispatch[1]}", flush=True)
                    indexed = re.search(r"BROKER_PULL_INDEX (\d+) (\d+) ([0-9a-f]{64})", output)
                    if PROJECTED and shape == "canonical":
                        evidence = json.dumps(selected_fixture,separators=(",", ":")).encode()
                        assert indexed and int(indexed[1]) == (483 if REALISTIC else len(entries))
                        assert int(indexed[2]) == len(evidence) and indexed[3] == hashlib.sha256(evidence).hexdigest()
                        print("PRIVATE_SELECTED_FULL_EVIDENCE_MATCH", indexed[1], indexed[2], flush=True)
                    else:
                        assert not indexed, "unsupported checkpoint unexpectedly used the projection"
            if stats is not None:
                print(f"REALISTIC_PSS {mode} {prep_held=} {before_held=} {after_held=} frontend_worker_combined_settled_kib={stats}", flush=True)
                assert stats[0] > 0 and stats[2] > 0 and stats[3] > 0
                if mode == "broker":
                    assert stats[4], "private worker did not retire"
            if mode == "broker" and not held:
                phases = re.findall(r"BROKER_PULL_PHASE (\w+) (\d+) (\d+) (\d+) (\w+)", output)
                assert [row[0] for row in phases] == ["BEFORE", "AFTER"]
                assert phases[-1][-1] == ("bounded" if verify == "bounded" and shape == "canonical" else "full"), output
                print(f"BROKER_PULL_PHASE_US {phases}", flush=True)
        finally:
            if front.poll() is None:
                front.kill()
                front.wait(timeout=5)


if REALISTIC:
    available = int(re.search(r"^MemAvailable:\s+(\d+) kB", Path("/proc/meminfo").read_text(), re.M).group(1))
    assert available >= 8 * 1024 * 1024, "isolated realistic run requires >=8GiB immediately available"
    if not PREPARED:
        scenario("inline")
    scenario("broker", verify="bounded")
elif PREPARED:
    scenario("broker", verify="bounded")
    for case in ("cancel","stale","timeout","invalid"):
        scenario("broker", verify="bounded", prep_fault=case)
    scenario("broker", "lost-before", verify="bounded")
    scenario("broker", "write-after-prep", verify="bounded")
    if PROJECTED:
        scenario("broker", verify="bounded", shape="rollover")
        scenario("broker", verify="bounded", shape="legacy", prep_fault="legacy")
elif os.environ.get("POST_APOLLO_BOUNDED_TERMINAL_ABBA") == "1":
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
