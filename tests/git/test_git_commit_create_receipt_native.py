#!/usr/bin/env python3
"""Exercise the actual Changes Create Commit and FileView owner on private Git only."""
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
assert re.search(r"onTriggered:\s*root.changesService.commit\(\s*commitInput.text,\s*root.commitAmend,", view)
journal = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}", shell)
changes = re.search(r"(?ms)^    GitChangesService \{\n        id: changesService\n.*?^    \}", shell)
assert journal and changes and "selectionEpoch: gitService.repoSelectionEpoch" in changes.group()
fixture = (ROOT / "tests/git/fixtures/GitCommitCreateReceiptNative.qml").read_text()
message = "Approved creation\n\nExact second paragraph."

for condition in ("success", "empty", "unborn", "split", "message", "epoch", "index", "head",
                  "no-staged", "before-fail", "after-fail"):
    with tempfile.TemporaryDirectory(prefix="gitw-commit-receipt-") as tmp:
        scratch = Path(tmp)
        scene = scratch / "scene"
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        mount = changes.group()
        if condition in ("index", "head"):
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
        repo = scratch / "repo"

        def git(*args):
            return subprocess.check_output(["git", *map(str, args)], env=env, cwd=scratch, text=True).strip()

        git("init", "-q", "-b", "main", repo)
        baseline = ""
        if condition != "unborn":
            (repo / "mixed.txt").write_text("baseline\n")
            git("-C", repo, "add", "mixed.txt")
            git("-C", repo, "commit", "-qm", "baseline")
            baseline = git("-C", repo, "rev-parse", "HEAD")
            if condition == "head":
                git("-C", repo, "branch", "other-head", baseline)

        if condition not in ("no-staged", "empty"):
            (repo / "mixed.txt").write_text("approved stage\n")
            git("-C", repo, "add", "mixed.txt")
            # The same file has different staged and working copies: commit
            # must keep the second copy on disk and use the approved first one.
            (repo / "mixed.txt").write_text("keep unstaged\n")
        (repo / "other.txt").write_text("not part of the approved commit\n")
        if condition == "split":
            git("-C", repo, "update-index", "--split-index")
            assert list((repo / ".git").glob("sharedindex.*"))

        console, go = scratch / "fixture.log", scratch / "fixture-go"
        process_env = dict(env, GIT_COMMIT_CREATE_FIXTURE_REPO=str(repo),
                           GIT_COMMIT_CREATE_FIXTURE_CONDITION=condition, GIT_COMMIT_CREATE_FIXTURE_GO=str(go))
        if condition == "after-fail":
            process_env["GIT_CONFIG_VALUE_0"] = str(repo / ".git/hooks")
        with console.open("w") as stream:
            process = subprocess.Popen(["qs", "-p", str(scene / "config.qml"), "--no-color"],
                                       cwd=scene, env=process_env, stdout=stream, stderr=subprocess.STDOUT, text=True)
        try:
            deadline = time.monotonic() + 8
            while not (match := re.search(r"GIT_COMMIT_CREATE_DATA (.+)", console.read_text())):
                assert process.poll() is None and time.monotonic() < deadline, console.read_text()
                time.sleep(.02)
            data = Path(match.group(1))
            assert data.is_relative_to(scratch / "XDG_DATA_HOME")
            if condition == "before-fail":
                data.mkdir(parents=True, exist_ok=True)
                (data / "git-operation-journal-delta.json").mkdir()
            if condition == "after-fail":
                hook = repo / ".git/hooks/post-commit"
                path = shlex.quote(str(data / "git-operation-journal-delta.json"))
                hook.write_text(f"#!/bin/sh\nrm -- {path} && mkdir -- {path}\n")
                hook.chmod(0o700)
            go.write_text("ready")
            process.wait(timeout=22)
            output = console.read_text()
            print(output)
            assert process.returncode == 0 and f"GIT_COMMIT_CREATE_RECEIPT_PASS {condition}" in output
            assert not any(t in output for t in ("GIT_COMMIT_CREATE_RECEIPT_FAIL", "TypeError:", "ReferenceError:"))
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)

        created = condition in ("success", "unborn", "split", "empty", "after-fail")
        if created:
            assert git("-C", repo, "log", "-1", "--format=%B") == message
            assert git("-C", repo, "show", "HEAD:mixed.txt") == ("baseline" if condition == "empty" else "approved stage")
            assert git("-C", repo, "ls-tree", "--name-only", "HEAD", "other.txt") == ""
            assert git("-C", repo, "rev-parse", "HEAD") != baseline
            assert git("-C", repo, "diff", "--cached", "--name-only") == ""
        else:
            assert git("-C", repo, "rev-parse", "HEAD") == baseline
            names = git("-C", repo, "diff", "--cached", "--name-only").splitlines()
            assert names == ([] if condition == "no-staged" else ["mixed.txt", "other.txt"] if condition == "index" else ["mixed.txt"])
        if condition not in ("no-staged", "empty"):
            assert (repo / "mixed.txt").read_text() == "keep unstaged\n"
        assert (repo / "other.txt").read_text() == "not part of the approved commit\n"
        assert git("-C", repo, "branch", "--show-current") == ("other-head" if condition == "head" else "main")

        checkpoint = json.loads((data / "git-operation-journal.json").read_text())
        record, = checkpoint["entries"]
        assert record["kind"] == "CHANGES/COMMIT"
        assert record["status"] == ("RUNNING" if condition == "before-fail" else "COMPLETE" if created else "FAILED")
        assert record["metadata"]["arguments"] == [message, "0", "", "1" if condition == "empty" else "0"]
        assert "commitCreateWitness" not in record["before"]
        assert record["after"] is None or "commitCreateWitness" not in record["after"]
print("Git Changes Commit Create actual native receipt proof: PASS")
