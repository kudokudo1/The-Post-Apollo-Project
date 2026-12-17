#!/usr/bin/env python3
"""Actual GitW Branch Create and its one journal owner; disposable repositories only."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
import shlex

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
shell = (ROOT / "widgets/GitW.qml").read_text()
view = (ROOT / "widgets/GitBranchesView.qml").read_text()
assert re.search(r"branchWorkspaceService.createBranch\(\s*name,\s*root.newBranchStartPoint\(\)", view)
journal = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}", shell)
branch = re.search(r"(?ms)^    GitBranchWorkspaceService \{\n        id: branchWorkspaceService\n.*?^    \}", shell)
assert journal and branch and "selectionEpoch: gitService.repoSelectionEpoch" in branch.group()
fixture = (ROOT / "tests/git/fixtures/GitBranchCreateReceiptNative.qml").read_text()

for condition in ("success", "epoch", "arguments", "ref-moved", "bad-start", "duplicate", "invalid",
                  "before-fail", "after-fail"):
    with tempfile.TemporaryDirectory(prefix="gitw-branch-receipt-") as tmp:
        scratch = Path(tmp)
        scene = scratch / "scene"
        shutil.copytree(ROOT / "services/git", scene / "services/git")
        (scene / "config.qml").write_text(fixture.replace("// EXACT_PRODUCTION_JOURNAL", journal.group())
                                         .replace("// EXACT_PRODUCTION_BRANCH_WORKSPACE", branch.group()))
        env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "GH_", "GITHUB_"))
               and k not in ("WAYLAND_SOCKET", "SWAYSOCK", "DBUS_SESSION_BUS_ADDRESS")}
        for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
            path = scratch / key
            path.mkdir(mode=0o700)
            env[key] = str(path)
        env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="",
                   WAYLAND_DISPLAY="", POST_APOLLO_GIT_JOURNAL_DELTA="1", GIT_CONFIG_NOSYSTEM="1",
                   GIT_CONFIG_GLOBAL=os.devnull, GIT_ALLOW_PROTOCOL="file", GIT_CONFIG_COUNT="1",
                   GIT_CONFIG_KEY_0="core.hooksPath", GIT_CONFIG_VALUE_0=os.devnull,
                   GIT_AUTHOR_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.test",
                   GIT_COMMITTER_NAME="Fixture", GIT_COMMITTER_EMAIL="fixture@example.test",
                   GIT_TERMINAL_PROMPT="0")
        remote, author, repo = (scratch / x for x in ("remote.git", "author", "repo"))

        def git(*args):
            return subprocess.check_output(["git", *map(str, args)], env=env, cwd=scratch, text=True).strip()

        git("init", "-q", "--bare", "-b", "main", remote)
        git("init", "-q", "-b", "main", author)
        git("-C", author, "commit", "-qm", "remote baseline", "--allow-empty")
        git("-C", author, "push", "-q", remote, "main")
        git("clone", "-q", remote, repo)
        target_oid = git("-C", repo, "rev-parse", "origin/main")
        git("-C", repo, "commit", "-qm", "local only", "--allow-empty")
        local_oid = git("-C", repo, "rev-parse", "HEAD")
        git("-C", repo, "branch", "starting", target_oid)
        name = "already-present" if condition == "duplicate" else "invalid branch" if condition == "invalid" else "verified-create"
        if condition == "duplicate":
            git("-C", repo, "branch", name, local_oid)
        (repo / "unchanged.txt").write_text("fixture's dirty file")

        scenario_env = dict(env)
        if condition == "after-fail":
            scenario_env["GIT_CONFIG_VALUE_0"] = str(repo / ".git/hooks")
        console = scratch / "fixture.log"
        go = scratch / "fixture-go"
        with console.open("w") as stream:
            process = subprocess.Popen(
                ["qs", "-p", str(scene / "config.qml"), "--no-color"], cwd=scene,
                env=dict(scenario_env, GIT_BRANCH_CREATE_FIXTURE_REPO=str(repo), GIT_BRANCH_CREATE_FIXTURE_NAME=name,
                         GIT_BRANCH_CREATE_FIXTURE_CONDITION=condition, GIT_BRANCH_CREATE_FIXTURE_OTHER_OID=local_oid,
                         GIT_BRANCH_CREATE_FIXTURE_GO=str(go)),
                stdout=stream, stderr=subprocess.STDOUT, text=True)
        try:
            deadline = time.monotonic() + 8
            while not (match := re.search(r"GIT_BRANCH_CREATE_DATA (.+)", console.read_text())):
                assert process.poll() is None and time.monotonic() < deadline, console.read_text()
                time.sleep(.02)
            data = Path(match.group(1))
            assert data.is_relative_to(scratch / "XDG_DATA_HOME")
            if condition == "before-fail":
                data.mkdir(parents=True, exist_ok=True)
                (data / "git-operation-journal-delta.json").mkdir()
            if condition == "after-fail":
                # This checkout's own ref transaction hook blocks only the
                # second partition after actual branch creation.
                delta = shlex.quote(str(data / "git-operation-journal-delta.json"))
                hook = repo / ".git/hooks/reference-transaction"
                hook.write_text("#!/bin/sh\nif [ \"$1\" = committed ] && grep -q ' refs/heads/verified-create$'; then\n"
                                f"  rm -- {delta} && mkdir -- {delta}\nfi\n")
                hook.chmod(0o700)
            go.write_text("ready")
            process.wait(timeout=22)
            output = console.read_text()
            print(output)
            assert process.returncode == 0 and f"GIT_BRANCH_CREATE_RECEIPT_PASS {condition}" in output
            assert not any(t in output for t in ("GIT_BRANCH_CREATE_RECEIPT_FAIL", "TypeError:", "ReferenceError:"))
        finally:
            if process.poll() is None:
                process.kill()
                process.wait(timeout=5)

        assert git("-C", repo, "rev-parse", "HEAD") == local_oid
        assert (repo / "unchanged.txt").read_text() == "fixture's dirty file"
        assert git("-C", repo, "branch", "--list", "other-unapproved") == ""
        if condition in ("success", "after-fail"):
            assert git("-C", repo, "rev-parse", name) == target_oid
            assert git("-C", repo, "rev-parse", "--abbrev-ref", name + "@{upstream}") == "origin/main"
        elif condition == "duplicate":
            assert git("-C", repo, "rev-parse", name) == local_oid
        else:
            assert git("-C", repo, "branch", "--list", "verified-create") == ""
        if condition != "bad-start":
            checkpoint = json.loads((data / "git-operation-journal.json").read_text())
            record, = checkpoint["entries"]
            assert record["kind"] == "BRANCH_WORKSPACE/CREATE"
            assert record["status"] == ("RUNNING" if condition == "before-fail"
                                        else "COMPLETE" if condition in ("success", "after-fail") else "FAILED")
print("Git Branch Create real native receipt proof: PASS")
