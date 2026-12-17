#!/usr/bin/env python3
"""Real private worker and the actual Operations view, generated journal only."""
import hashlib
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
with tempfile.TemporaryDirectory(prefix="gitw-private-owner-", dir="/tmp") as path:
    base = Path(path)
    scene = base / "scene"
    scene.mkdir()
    shutil.copytree(ROOT / "components", scene / "components")
    shutil.copytree(ROOT / "services/git", scene / "services/git")
    (scene / "widgets").mkdir()
    shutil.copy2(ROOT / "widgets/GitOperationsView.qml", scene / "widgets/GitOperationsView.qml")
    for name in ("GitJournalPrivateReviewNative.qml", "GitJournalPrivateWorkerNative.qml", "GitJournalPrivateReview.js"):
        shutil.copy2(ROOT / "tests/git/fixtures" / name, scene / name)
    env = os.environ.copy()
    for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
        place = base / key
        place.mkdir(mode=0o700)
        env[key] = str(place)
    private = base / "private-data"
    private.mkdir(mode=0o700)
    repo = base / "local"
    repo.mkdir()
    env.pop("WAYLAND_SOCKET", None)
    env.pop("SWAYSOCK", None)
    env.pop("DBUS_SESSION_BUS_ADDRESS", None)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="", WAYLAND_DISPLAY="",
               GITW_PRIVATE_FIXTURE_ROOT=str(base), GITW_PRIVATE_FIXTURE_REPO=str(repo),
               GITW_PRIVATE_FIXTURE_SOCKET=str(base / "private.sock"), GITW_PRIVATE_FIXTURE_EPOCH=secrets.token_hex(20),
               GITW_PRIVATE_FIXTURE_TOKEN=secrets.token_hex(24), GITW_PRIVATE_FIXTURE_REVIEW_ONLY="1",
               GITW_PRIVATE_FIXTURE_REVIEW_FAST_EXPIRE="1",
               POST_APOLLO_GIT_JOURNAL_DELTA="1")
    path_log = base / "worker.log"
    with path_log.open("w") as log:
        worker = subprocess.Popen(["qs", "-p", str(scene / "GitJournalPrivateWorkerNative.qml"), "--no-color"],
                                  env=dict(env, XDG_DATA_HOME=str(private)), cwd=scene, stdout=log, stderr=subprocess.STDOUT)
    try:
        deadline = time.monotonic() + 8
        while not (match := re.search(r"PRIVATE_WRITER_DATA (.+)", path_log.read_text())):
            assert worker.poll() is None and time.monotonic() < deadline, path_log.read_text()
            time.sleep(.02)
        data = Path(match.group(1))
        assert data.is_relative_to(private)
        data.mkdir(parents=True, exist_ok=True)
        assert not list(data.iterdir()), "no boot reads/writes to initialize wrong journal"
        # Add both an unqualified legacy file and a raw RUNNING record; an
        # ordinary recovery-owner load could import or repair, not this scan.
        legacy = scene / "git-operation-journal.json"
        legacy.write_text("PRIVATE_SENTINEL legacy")
        ledger = data / "git-operation-journal.json"
        delta = data / "git-operation-journal-delta.json"
        record = dict(repository=str(repo), kind="BRANCH_WORKSPACE/CREATE", status="COMPLETE",
                      metadata={"unpublished": "PRIVATE_SENTINEL"}, detail="PRIVATE_SENTINEL",
                      before={"branch": "main", "head": "ab"*20, "refs": ["PRIVATE_SENTINEL"*24000]},
                      after={"branch": "main", "head": "cd"*20})
        entries = [dict(record, id=f"fixture-{n}", status="RUNNING" if not n else "COMPLETE")
                   for n in range(45)] + [dict(record, id="other", repository=str(base / "other"))]
        ledger.write_text(json.dumps(dict(schemaVersion=1, checkpointGeneration=7, entries=entries)))
        delta.write_text(json.dumps(dict(deltaVersion=1, baseGeneration=7, records=[])))
        pristine = {p: hashlib.sha256(p.read_bytes()).digest() for p in (ledger, delta, legacy)}

        def wire(payload):
            with socket.socket(socket.AF_UNIX) as peer:
                peer.settimeout(2)
                peer.connect(env["GITW_PRIVATE_FIXTURE_SOCKET"])
                peer.sendall((json.dumps(payload) + "\n").encode())
                return peer.recv(4096)

        auth = dict(epoch=env["GITW_PRIVATE_FIXTURE_EPOCH"], token=env["GITW_PRIVATE_FIXTURE_TOKEN"])
        assert wire(dict(auth, token="invalid", review=dict(operation="list", route=1, requestId=1))) == b""
        assert wire(dict(auth, ticket={"phase": "BEFORE"})) == b"", "read-only fixture refuses writer requests"
        assert wire(dict(auth, review=dict(operation="list", route=1, requestId=2))) == b"", "skipped/replayed sequence"
        assert "PRIVATE_REVIEW_list" not in path_log.read_text(), "no review launched without UI demand"
        with socket.socket(socket.AF_UNIX) as peer:
            peer.settimeout(2)
            peer.connect(env["GITW_PRIVATE_FIXTURE_SOCKET"])
            request = (json.dumps(dict(auth, review=dict(operation="close", route=1, requestId=1))) + "\n").encode()
            peer.sendall(request + request)
            assert peer.recv(4096) == b"", "duplicate request ID disconnects without repeating access"
        result = subprocess.run(["qs", "-p", str(scene / "GitJournalPrivateReviewNative.qml"), "--no-color"],
                                env=env, cwd=scene, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=18)
        print(result.stdout)
        assert result.returncode == 0 and "PRIVATE_REVIEW_NATIVE_PASS" in result.stdout, path_log.read_text()
        assert not any(t in result.stdout for t in ("PRIVATE_REVIEW_FAIL", "TypeError:", "ReferenceError:"))
        good_delta = delta.read_bytes()
        delta.write_text(json.dumps(dict(deltaVersion=1, baseGeneration=6, records=[])))
        packet = wire(dict(auth, review=dict(operation="list", route=1, requestId=1)))
        assert json.loads(packet)["review"]["result"] == {"error": "REVIEW OWNER NOT READY"}
        assert delta.read_text() == json.dumps(dict(deltaVersion=1, baseGeneration=6, records=[]))
        delta.write_bytes(good_delta)
        with socket.socket(socket.AF_UNIX) as peer:
            peer.settimeout(3)
            peer.connect(env["GITW_PRIVATE_FIXTURE_SOCKET"])
            with peer.makefile("rb") as reader:
                def query(**request):
                    peer.sendall((json.dumps(dict(auth, review=request)) + "\n").encode())
                    return json.loads(reader.readline(48 * 1024))["review"]["result"]
                page = query(operation="list", route=1, requestId=1)
                row = page["rows"][0]
                time.sleep(1.65)
                assert query(operation="detail", route=1, requestId=2, index=row["sourceIndex"],
                             key=row["key"], generation=page["generation"]) == {"error": "REVIEW SELECTION IS STALE"}
        assertions = re.findall(r"PRIVATE_REVIEW_(list|detail) (\d+)", path_log.read_text())
        assert [x[0] for x in assertions].count("list") == 4
        assert all(int(n) < (48*1024 if kind == "list" else 4096) for kind, n in assertions)
        assert all(hashlib.sha256(p.read_bytes()).digest() == sha for p, sha in pristine.items())
        assert int(ledger.stat().st_size) > 10_000_000
        print(f"Private Operations review: {ledger.stat().st_size} checkpoint bytes, reply lengths {assertions}; disk unchanged")
    finally:
        worker.terminate()
        worker.wait(timeout=5)
