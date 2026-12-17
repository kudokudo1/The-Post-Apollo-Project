#!/usr/bin/env python3
"""Proof only: actual GitW worker, inherited lease + authenticated socket + crash hold."""
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import socket
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
sys.path.insert(0, str(ROOT / "tests/git/fixtures"))
from gitw_private_custody import Custody, Hold


def refuses(fn, part):
    try:
        fn()
    except Hold as e:
        assert part in str(e), repr(e)
    else:
        raise AssertionError("failed open: " + part)


def digest(*paths):
    return [hashlib.sha256(p.read_bytes()).digest() for p in paths]


def current_record(base, sidecar, operation_id):
    checkpoint, overlay = (json.loads(p.read_bytes()) for p in (base, sidecar))
    assert checkpoint["schemaVersion"] == 1 and overlay["deltaVersion"] == 1
    assert checkpoint["checkpointGeneration"] == overlay["baseGeneration"]
    assert len({r["id"] for r in checkpoint["entries"]}) == len(checkpoint["entries"])
    assert len({r["id"] for r in overlay["records"]}) == len(overlay["records"])
    entries = {r["id"]: r for r in checkpoint["entries"]}
    entries.update({r["id"]: r for r in overlay["records"]})
    return entries[operation_id]


def scenario(mode):
    with tempfile.TemporaryDirectory(prefix="gitw-private-owner-", dir="/tmp") as path:
        root = Path(path)
        scene, repo, private = (root / name for name in ("scene", "local", "private-data"))
        repo.mkdir()
        private.mkdir(mode=0o700)
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        for name in ("GitJournalPrivateWorkerNative.qml", "GitJournalPrivateReview.js"):
            candidate = ROOT / "tests/git/fixtures" / name
            if candidate.is_file():
                shutil.copy2(candidate, scene / name)
        env = {k:v for k,v in os.environ.items() if not k.startswith(("GIT_", "GH_", "GITHUB_"))
               and k not in ("WAYLAND_SOCKET", "SWAYSOCK", "DBUS_SESSION_BUS_ADDRESS")}
        for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
            (root / key).mkdir(mode=0o700)
            env[key] = str(root / key)
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="", WAYLAND_DISPLAY="",
                   XDG_DATA_HOME=str(private), GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_AUTHOR_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.test",
                   GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.test",
                   GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="core.hooksPath", GIT_CONFIG_VALUE_0=os.devnull,
                   GIT_ALLOW_PROTOCOL="file", POST_APOLLO_GIT_JOURNAL_DELTA="1",
                   GITW_PRIVATE_FIXTURE_ROOT=str(root), GITW_PRIVATE_FIXTURE_REPO=str(repo),
                   GITW_PRIVATE_FIXTURE_SOCKET=str(root / "private.sock"),
                   GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20), GITW_PRIVATE_FIXTURE_TOKEN=secrets.token_hex(24))

        def git(*args):
            return subprocess.check_output(["git", "-C", str(repo), *args], env=env, cwd=root, text=True).strip()

        git("init", "-q", "-b", "main")
        git("commit", "-qm", "generated test commit", "--allow-empty")
        head = git("rev-parse", "HEAD")
        owner = Custody(root, repo, env, scene)
        next_env = dict(env, GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20))
        duplicate = Custody(root, repo, next_env, scene)
        reader = None
        try:
            owner.acquire()
            console = root / "worker.log"
            owner.launch(console)
            deadline = time.monotonic() + 8
            while not (match := re.search(r"PRIVATE_WRITER_DATA (.+)", console.read_text())):
                assert owner.child.poll() is None and time.monotonic() < deadline, console.read_text()
                time.sleep(.02)
            data = Path(match.group(1))
            assert data.is_relative_to(private)
            data.mkdir(parents=True, exist_ok=True)
            base, sidecar = (data / name for name in ("git-operation-journal.json", "git-operation-journal-delta.json"))
            base.write_text(json.dumps(dict(schemaVersion=1, checkpointGeneration=7, entries=[])))
            sidecar.write_text(json.dumps(dict(deltaVersion=1, baseGeneration=7, records=[])))
            legacy = scene / "git-operation-journal.json"
            legacy.write_text('{"sentinel":"never import legacy into managed owner"}')
            prior = digest(base, sidecar, legacy)
            owner.hand_lock_to_child()
            # A separately opened lock must remain unavailable even after the
            # supervisor released its own descriptor. The child owns it now.
            refuses(duplicate.acquire, "EXCLUSIVE OWNER")
            forged_listener = socket.socket(socket.AF_UNIX)
            fake = root / "forged.sock"
            forged_listener.bind(str(fake))
            forged_listener.listen(1)
            # Even an existing listening pathname is not this selected child.
            owner.env = dict(env, GITW_PRIVATE_FIXTURE_SOCKET=str(fake))
            try:
                refuses(owner.bind, "UNTRUSTED WORKER PEER")
            finally:
                owner.env = env
                forged_listener.close()
            actual_start = owner.start
            owner.start += 1
            try:
                refuses(owner.bind, "UNTRUSTED WORKER PEER")
            finally:
                owner.start = actual_start
            ticket = dict(requestId=1, phase="BEFORE", repository=str(repo), epoch=8, action="pull", operationId="")
            snapshot = dict(repository=str(repo), head=head, branch="main", recoveryClass="REF_RECOVERABLE")
            with owner.bind() as unrelated:
                owner.socket.sendall((json.dumps({"epoch": next_env["GITW_PRIVATE_FIXTURE_EPOCH"],
                    "token": env["GITW_PRIVATE_FIXTURE_TOKEN"], "ticket": ticket,
                    "snapshot": snapshot}) + "\n").encode())
                assert unrelated.readline(128) == b"", "exact child rejected an outdated/foreign session"
                owner.socket.close()
            assert digest(base, sidecar, legacy) == prior
            reader = owner.bind()
            owner.fence(ticket, snapshot)
            if mode == "before-send-loss":
                owner.kill_worker()
                assert digest(base, sidecar, legacy) == prior
                refuses(duplicate.acquire, "UNRECONCILED")
                assert digest(base, sidecar, legacy) == prior
                assert duplicate.reconcile_held(base, sidecar) == ("NO_DURABLE_BEFORE_FOUND_HELD", None)
                return print("PRIVATE_CUSTODY_PASS before-send-loss")
            started = owner.request(reader, ticket, snapshot)
            operation = started["operationId"]
            first = current_record(base, sidecar, operation)
            assert first["status"] == "RUNNING" and first["before"]["head"] == head
            assert first["metadata"]["durableSession"] is True
            assert first["metadata"]["custodySession"] == env["GITW_PRIVATE_FIXTURE_EPOCH"]
            if mode != "before-loss":
                cancel = dict(ticket, requestId=2, phase="CANCEL", operationId=operation)
                terminal = owner.request(reader, cancel, snapshot)
                last = current_record(base, sidecar, operation)
                assert last["status"] == "FAILED" and last["after"]["head"] == head
                if mode == "owner-loss-during-verification":
                    def observed_then_lost():
                        assert owner.reconcile_held(base, sidecar) == ("TERMINAL_FOUND_WITHOUT_RELEASE_HELD", operation)
                        owner.kill_worker()
                        return True
                    refuses(lambda: owner.clear_after_verified_terminal(terminal, operation, "CANCEL", base, sidecar,
                                                                         bounded=observed_then_lost), "OWNER LOST")
                if mode == "clean":
                    owner.clear_after_verified_terminal(terminal, operation, "CANCEL", base, sidecar)
                    refuses(duplicate.acquire, "EXCLUSIVE OWNER")
            after = digest(base, sidecar, legacy)
            assert after != prior and after[2] == prior[2] and git("rev-parse", "HEAD") == head
            owner.kill_worker()
            if mode == "clean":
                duplicate.acquire()
                assert not owner.marker.exists()
            else:
                refuses(duplicate.acquire, "UNRECONCILED")
                assert owner.marker.exists()
                status = "RUNNING" if mode == "before-loss" else "FAILED"
                assert current_record(base, sidecar, operation)["status"] == status
                assert duplicate.reconcile_held(base, sidecar) == (
                    "DURABLE_RUNNING_HELD" if mode == "before-loss" else "TERMINAL_FOUND_WITHOUT_RELEASE_HELD", operation)
                # A concurrent/torn epoch cannot become an empty/clean status.
                contents = sidecar.read_bytes()
                sidecar.write_text(json.dumps(dict(deltaVersion=1, baseGeneration=8, records=[])))
                assert duplicate.reconcile_held(base, sidecar) == ("PAIR_INVALID_HELD", None)
                refuses(duplicate.acquire, "UNRECONCILED")
                sidecar.write_bytes(contents)
            assert digest(base, sidecar, legacy) == after
            print(f"PRIVATE_CUSTODY_PASS {mode}")
        finally:
            if reader is not None:
                reader.close()
            duplicate.close()
            owner.close()


for case in ("clean", "before-send-loss", "before-loss", "terminal-verified-not-cleared", "owner-loss-during-verification"):
    scenario(case)
