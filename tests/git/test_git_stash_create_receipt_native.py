#!/usr/bin/env python3
"""Real Stash Create with one FileView owner, only generated local Git worktrees."""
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
view = (ROOT / "widgets/GitChangesView.qml").read_text()
assert "STASH NOW" in view and re.search(r"onTriggered:\s*root.changesService.stash\(", view)
journal = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}", shell)
changes = re.search(r"(?ms)^    GitChangesService \{\n        id: changesService\n.*?^    \}", shell)
assert journal and changes and "selectionEpoch: gitService.repoSelectionEpoch" in changes.group()
fixture = (ROOT / "tests/git/fixtures/GitStashCreateReceiptNative.qml").read_text()
explicit_limit = 256 * 1024 * 1024

for condition in ("all", "keep-index", "staged", "staged-unrelated", "staged-exact", "clean", "no-staged",
                  "stale-mode", "stale-epoch", "raw-untracked", "index", "head", "stack",
                  "symlink", "staged-symlink", "special", "too-large", "masked", "sparse", "nested", "before-fail", "after-fail"):
    with tempfile.TemporaryDirectory(prefix="gitw-stash-receipt-") as tmp:
        scratch = Path(tmp)
        scene, repo = scratch / "scene", scratch / "repo"
        repo.mkdir()
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        mount = changes.group()
        if condition in ("stack", "index", "head"):
            mount = mount.replace("operationJournal: operationJournalService", "operationJournal: delayedReceipt")
        (scene / "config.qml").write_text(fixture.replace("// EXACT_PRODUCTION_JOURNAL", journal.group())
                                         .replace("// EXACT_PRODUCTION_CHANGES", mount))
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
                                           cwd=scratch, env=env, text=True, stderr=subprocess.PIPE).strip()

        git("init", "-q", "-b", "main", repo)
        (repo / "staged.txt").write_text("base staged\n")
        (repo / "tracked.txt").write_text("base worktree\n")
        (repo / ".gitignore").write_text("ignored.txt\n")
        (repo / ".gitattributes").write_text("untracked.txt text eol=lf\n")
        git("add", "--all")
        git("commit", "-qm", "original")
        original = git("rev-parse", "HEAD")
        git("branch", "external-branch", original)

        mode = "staged" if condition in ("staged", "staged-unrelated", "staged-exact", "staged-symlink", "no-staged") else "keep-index" if condition == "keep-index" else "all"
        if condition == "stack":
            (repo / "tracked.txt").write_text("protected old stash\n")
            git("stash", "push", "-m", "protected")
        old_stashes = git("stash", "list", "--format=%H").splitlines()
        other_ref = git("rev-parse", "HEAD")
        if condition not in ("clean", "no-staged"):
            (repo / "staged.txt").write_text("approved index\n")
            git("add", "staged.txt")
        if condition not in ("clean", "staged-exact"):
            (repo / "tracked.txt").write_text("approved unstaged\n")
        if condition not in ("clean", "masked"):
            (repo / "untracked.txt").write_bytes(b"raw original\n")
        initial_normalized_oid = git("hash-object", "--", "untracked.txt") if (repo / "untracked.txt").exists() else ""
        expected_legacy = (subprocess.check_output(["git", "-C", str(repo), "hash-object", "--stdin"],
                           input=b"untracked.txt\0" + initial_normalized_oid.encode() + b"\n", env=env).decode().strip()
                           if initial_normalized_oid else "")
        (repo / "ignored.txt").write_text("ignored fixture secret")
        if condition in ("symlink", "staged-symlink"):
            (scratch / "not-a-stash-input").write_text("must not open outside worktree")
            (repo / "linked-out").symlink_to(scratch / "not-a-stash-input")
        if condition == "special":
            (repo / "tracked.txt").unlink()
            os.mkfifo(repo / "tracked.txt")
        if condition == "too-large":
            with (repo / "big-file").open("wb") as stream:
                stream.truncate(explicit_limit + 1)
        if condition == "masked":
            git("update-index", "--assume-unchanged", "tracked.txt")
        if condition == "sparse":
            git("update-index", "--skip-worktree", "tracked.txt")
        if condition == "nested":
            git("init", "-q", "nested")
            (repo / "nested" / "untracked").write_text("unsupported nested repository")

        console, go = scratch / "fixture.log", scratch / "fixture-go"
        process_env = dict(env, GIT_STASH_FIXTURE_REPO=str(repo), GIT_STASH_FIXTURE_MODE=mode,
                           GIT_STASH_FIXTURE_CONDITION=condition, GIT_STASH_FIXTURE_GO=str(go),
                           GIT_STASH_FIXTURE_OTHER_REF=other_ref)
        if condition == "after-fail":
            process_env["GIT_CONFIG_VALUE_0"] = str(repo / ".git/hooks")

        with console.open("w") as stream:
            process = subprocess.Popen(["qs", "-p", str(scene / "config.qml"), "--no-color"],
                                       cwd=scene, env=process_env, stdout=stream, stderr=subprocess.STDOUT, text=True)
        try:
            deadline = time.monotonic() + 8
            while not (match := re.search(r"GIT_STASH_CREATE_DATA (.+)", console.read_text())):
                assert process.poll() is None and time.monotonic() < deadline, console.read_text()
                time.sleep(.02)
            data = Path(match.group(1))
            assert data.is_relative_to(scratch / "XDG_DATA_HOME")
            if condition == "before-fail":
                data.mkdir(parents=True, exist_ok=True)
                (data / "git-operation-journal-delta.json").mkdir()
            if condition == "after-fail":
                hook = repo / ".git/hooks/reference-transaction"
                delta = shlex.quote(str(data / "git-operation-journal-delta.json"))
                hook.write_text("#!/bin/sh\nif [ \"$1\" = committed ] && grep -q ' refs/stash$'; then\n"
                                f"  rm -- {delta} && mkdir -- {delta}\nfi\n")
                hook.chmod(0o700)
            go.write_text("ready")
            process.wait(timeout=25)
            output = console.read_text()
            print(output)
            assert process.returncode == 0 and f"GIT_STASH_CREATE_RECEIPT_PASS {condition}" in output
            assert not any(t in output for t in ("GIT_STASH_CREATE_FIXTURE_FAIL", "TypeError:", "ReferenceError:"))
            assert "ignored fixture secret" not in output and "raw original" not in output
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)

        creates = condition in ("all", "keep-index", "staged", "staged-unrelated", "staged-exact", "after-fail")
        stashes = git("stash", "list", "--format=%H").splitlines()
        assert git("rev-parse", "HEAD") == original and (repo / "ignored.txt").read_text() == "ignored fixture secret"
        if creates:
            assert len(stashes) == len(old_stashes) + 1 and stashes[1:] == old_stashes
            assert "Exact approved stash" in git("log", "-1", "--format=%s", "refs/stash")
            assert git("show", "refs/stash^2:staged.txt") == "approved index"
            assert (repo / "tracked.txt").read_text() == ("approved unstaged\n" if mode == "staged" and condition != "staged-exact" else "base worktree\n")
            assert (repo / "staged.txt").read_text() == ("approved index\n" if mode == "keep-index" else "base staged\n")
            if mode == "staged":
                assert (repo / "untracked.txt").read_bytes() == (b"raw original\r\n" if condition == "staged-unrelated" else b"raw original\n")
            else:
                assert not (repo / "untracked.txt").exists()
        elif condition == "stack":
            assert git("rev-parse", "refs/stash") == other_ref and len(stashes) == len(old_stashes) + 1
        else:
            assert stashes == old_stashes
        if not creates and condition not in ("clean", "special"):
            assert (repo / "tracked.txt").read_text() == "approved unstaged\n"
        if condition == "raw-untracked":
            assert (repo / "untracked.txt").read_bytes() == b"raw original\r\n"
            assert git("hash-object", "--", "untracked.txt") == initial_normalized_oid
        if condition in ("symlink", "staged-symlink", "special", "too-large", "masked", "sparse", "nested"):
            assert not (data / "git-operation-journal.json").exists()
        else:
            ledger = (data / "git-operation-journal.json").read_text()
            assert "raw original" not in ledger and "ignored fixture secret" not in ledger
            record, = json.loads(ledger)["entries"]
            assert record["kind"] == "CHANGES/STASH"
            assert record["status"] == ("RUNNING" if condition == "before-fail" else "COMPLETE" if creates else "FAILED")
            assert record["metadata"]["arguments"] == ["Exact approved stash", mode, "", ""]
            if expected_legacy:
                assert record["before"]["workingState"]["untrackedContentHash"] == expected_legacy
            if condition in ("all", "keep-index", "staged-exact"):
                assert record["recoveryClass"] == "CONTENT_RECOVERABLE", record["recoveryClass"]
print("Git Changes Stash Create actual native receipt proof: PASS")
