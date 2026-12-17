#!/usr/bin/env python3
"""Exact Operations admission through real recovery commands in generated repositories."""
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
shell = (ROOT / "widgets/GitW.qml").read_text()
view = (ROOT / "widgets/GitOperationsView.qml").read_text()
assert "root.recoveryService.executeSelected(root.selectedReview.selection)" in view
assert "operationJournal.reviewUndoSelectionAt(selectedRow.sourceIndex, selectedRow.id)" in view
journal = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}", shell)
recovery = re.search(r"(?ms)^    GitOperationRecoveryService \{\n        id: operationRecoveryService\n.*?^    \}", shell)
assert journal and recovery
fixture = (ROOT / "tests/git/fixtures/GitUndoSelectedAdmissionNative.qml").read_text()

for condition in ("success", "fake-receipt", "queued-stale", "duplicate-repo", "duplicate-local", "forged", "stale", "evicted", "already",
                  "saved-stale", "moved", "checked-out", "before-fail", "after-fail"):
    with tempfile.TemporaryDirectory(prefix="gitw-undo-selected-") as tmp:
        scratch = Path(tmp)
        scene, repo = scratch / "scene", scratch / "repo"
        repo.mkdir()
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        (scene / "config.qml").write_text(fixture.replace("// EXACT_PRODUCTION_JOURNAL", journal.group())
                                         .replace("// EXACT_PRODUCTION_RECOVERY", recovery.group()))
        env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "GH_", "GITHUB_"))
               and k not in ("WAYLAND_SOCKET", "SWAYSOCK", "DBUS_SESSION_BUS_ADDRESS")}
        for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
            path = scratch / key
            path.mkdir(mode=0o700)
            env[key] = str(path)
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="", WAYLAND_DISPLAY="",
                   POST_APOLLO_GIT_JOURNAL_DELTA="1", GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_ALLOW_PROTOCOL="file", GIT_CONFIG_COUNT="1", GIT_CONFIG_KEY_0="core.hooksPath",
                   GIT_CONFIG_VALUE_0=os.devnull, GIT_AUTHOR_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.test",
                   GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.test", GIT_TERMINAL_PROMPT="0")

        def git(*args):
            return subprocess.check_output(["git", "-C", str(repo), *map(str, args)],
                                           env=env, cwd=scratch, text=True).strip()

        git("init", "-q", "-b", "main")
        git("commit", "-qm", "initial", "--allow-empty")
        original_oid = git("rev-parse", "HEAD")
        git("branch", "created", original_oid)
        if condition == "moved":
            git("commit", "-qm", "external move", "--allow-empty")
            git("branch", "-f", "created", "HEAD")
        if condition == "checked-out":
            git("switch", "created")
        main_before = git("rev-parse", "main")
        branch_before = git("rev-parse", "created")
        head_before = git("branch", "--show-current")
        before = {"snapshotVersion": 1, "repository": str(repo), "head": original_oid,
                  "branch": "main", "recoveryClass": "REF_RECOVERABLE",
                  "refs": [{"ref": "refs/heads/main", "sha": original_oid, "objectType": "commit"}]}
        after = dict(before, refs=before["refs"] + [{
            "ref": "refs/heads/created", "sha": original_oid, "objectType": "commit"}])
        selected = {"schemaVersion": 1, "id": "undo-target", "repository": str(repo),
                    "kind": "BRANCH_WORKSPACE/CREATE", "status": "COMPLETE", "startedAt": "2026-01-01T00:00:00Z",
                    "before": before, "after": after, "recoveryClass": "REF_RECOVERABLE",
                    "metadata": {"source": "GitBranchWorkspaceService", "operation": "create",
                                 "arguments": ["created", "HEAD", ""]},
                    "undoState": "UNDONE" if condition == "already" else "NOT_IMPLEMENTED"}
        seed = [selected]
        if condition in ("duplicate-local", "duplicate-repo"):
            # Place duplicate first: legacy mark-by-ID would have selected it.
            seed.insert(0, dict(selected, kind="BRANCH_WORKSPACE/RENAME",
                                repository=str(repo if condition == "duplicate-local" else scratch / "unrelated")))
        if condition == "evicted":
            seed = [dict(id=f"fixture-{i}", repository=str(repo), kind="FIXTURE", status="COMPLETE")
                    for i in range(499)] + seed

        console, go = scratch / "fixture.log", scratch / "fixture-go"
        process_env = dict(env, GIT_UNDO_SELECTED_REPO=str(repo), GIT_UNDO_SELECTED_CONDITION=condition,
                           GIT_UNDO_SELECTED_GO=str(go))
        if condition == "after-fail":
            process_env["GIT_CONFIG_VALUE_0"] = str(repo / ".git/hooks")
        with console.open("w") as stream:
            process = subprocess.Popen(["qs", "-p", str(scene / "config.qml"), "--no-color"], cwd=scene,
                                       env=process_env, stdout=stream, stderr=subprocess.STDOUT, text=True)
        try:
            deadline = time.monotonic() + 8
            while not (match := re.search(r"GIT_UNDO_SELECTED_DATA (.+)", console.read_text())):
                assert process.poll() is None and time.monotonic() < deadline, console.read_text()
                time.sleep(.02)
            data = Path(match.group(1))
            assert data.is_relative_to(scratch / "XDG_DATA_HOME")
            data.mkdir(parents=True, exist_ok=True)
            ledger = data / "git-operation-journal.json"
            delta = data / "git-operation-journal-delta.json"
            ledger.write_text(json.dumps({"schemaVersion": 1, "checkpointGeneration": 1, "entries": seed}))
            if condition == "before-fail":
                delta.mkdir()
            else:
                delta.write_text(json.dumps({"deltaVersion": 1, "baseGeneration": 1, "records": []}))
            if condition == "after-fail":
                hook = repo / ".git/hooks/reference-transaction"
                path = shlex.quote(str(delta))
                hook.write_text("#!/bin/sh\nif [ \"$1\" = committed ] && grep -q ' refs/heads/created$'; then\n"
                                f"  rm -- {path} && mkdir -- {path}\nfi\n")
                hook.chmod(0o700)
            go.write_text("ready")
            process.wait(timeout=22)
            output = console.read_text()
            print(output)
            assert process.returncode == 0 and f"GIT_UNDO_SELECTED_PASS {condition}" in output
            assert not any(t in output for t in ("GIT_UNDO_SELECTED_FAIL", "TypeError:", "ReferenceError:"))
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)

        assert git("branch", "--show-current") == head_before and git("rev-parse", "main") == main_before
        if condition in ("success", "fake-receipt", "after-fail"):
            assert git("branch", "--list", "created") == ""
        else:
            assert git("rev-parse", "created") == branch_before
        rows = json.loads(ledger.read_text())["entries"]
        selected_disk, = (r for r in rows if r.get("id") == "undo-target" and r.get("kind") == "BRANCH_WORKSPACE/CREATE")
        inverse = [r for r in rows if r.get("kind") == "UNDO/BRANCH_WORKSPACE/CREATE"]
        if condition in ("duplicate-repo", "duplicate-local", "forged", "stale", "queued-stale", "evicted", "already"):
            assert not inverse and rows == seed
        else:
            inverse_record, = inverse
            assert inverse_record["status"] == ("RUNNING" if condition == "before-fail" else
                                                "COMPLETE" if condition in ("success", "fake-receipt", "after-fail") else "FAILED")
            assert inverse_record["metadata"]["originalOperationId"] == selected["id"]
        expected_mark = "UNDONE" if condition in ("already", "success", "fake-receipt") else (
            "UNDO_FAILED" if condition in ("moved", "checked-out") else "NOT_IMPLEMENTED")
        assert selected_disk["undoState"] == expected_mark
        if condition in ("success", "fake-receipt", "moved", "checked-out"):
            assert selected_disk["undoOperationId"] == inverse_record["id"]
        else:
            assert not selected_disk.get("undoOperationId")
print("GitW protected Undo selected admission actual native proof: PASS")
