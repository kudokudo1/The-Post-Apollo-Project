#!/usr/bin/env python3
"""Exercise the GitW production owner mount and real FileView against synthetic data."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
assert os.environ.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") == "CI_DISPOSABLE_ONLY"
shell = (ROOT / "widgets/GitW.qml").read_text()
client = (ROOT / "services/git/GitJournalClient.qml").read_text()
mount = re.search(r"(?ms)^    GitJournalClient \{\n        id: operationJournalService\n.*?^    \}", shell)
assert mount and shell.count("GitJournalClient {") == 1 and "GitOperationJournalService {" not in shell
assert client.count("GitOperationJournalService {") == 1
core = (ROOT / "services/git/GitJournalClientCore.qml").read_text()
assert "deferInitialLoad: true" in client and 'writerKind: "INLINE"' in client
assert core.count("factory.createObject(client)") == 1 and "Custody.claim(authority.custody, mode)" in core
assert "GitOperationJournalService {" not in core
for forbidden in ("Quickshell.env(", "Process {", "Socket {", "FileView {", 'writerKind: "WORKER"'):
    assert forbidden not in client and forbidden not in core, forbidden

with tempfile.TemporaryDirectory(prefix="git-journal-client-") as tmp:
    scratch = Path(tmp)
    scene = scratch / "scene"
    (scene / "services").mkdir(parents=True)
    shutil.copytree(ROOT / "services/git", scene / "services/git")
    qml = (ROOT / "tests/git/fixtures/GitJournalClientNative.qml").read_text()
    assert qml.count("// EXACT_PRODUCTION_CLIENT") == 1
    (scene / "shell.qml").write_text(qml.replace("// EXACT_PRODUCTION_CLIENT", mount.group()))
    env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
    for key in ("HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR"):
        path = scratch / key
        path.mkdir(mode=0o700)
        env[key] = str(path)
    env.update(QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", DISPLAY="",
               WAYLAND_DISPLAY="", POST_APOLLO_GIT_JOURNAL_DELTA="1")
    run = subprocess.run(["qs", "-p", str(scene / "shell.qml"), "--no-color"],
                         cwd=scene, env=env, text=True, capture_output=True, timeout=25)
    output = run.stdout + run.stderr
    print(output)
    assert run.returncode == 0 and "GIT_JOURNAL_CLIENT_NATIVE_PASS" in output
    assert not any(s in output for s in ("GIT_JOURNAL_CLIENT_FAIL", "TypeError:", "ReferenceError:", "Binding loop"))
    data = Path(re.search(r"GIT_JOURNAL_CLIENT_DATA (.+)", output).group(1))
    assert data.is_relative_to(scratch / "XDG_DATA_HOME")
    checkpoint = json.loads((data / "git-operation-journal.json").read_text())
    sidecar = json.loads((data / "git-operation-journal-delta.json").read_text())
    assert checkpoint["checkpointGeneration"] == sidecar["baseGeneration"]
    assert checkpoint["checkpointGeneration"] > 0 and sidecar["records"] == []
    assert [(r["kind"], r["status"], r["repository"], r["undoState"]) for r in checkpoint["entries"]] == [
        ("UNDO/CONTROL/PULL", "COMPLETE", "/fixture/repo-a", "NOT_IMPLEMENTED"),
        ("CONTROL/PULL", "FAILED", "/fixture/repo-b", "NOT_IMPLEMENTED"),
        ("CONTROL/PULL", "COMPLETE", "/fixture/repo-a", "UNDONE"),
    ]

    # A separate fresh app goes through the actual PHASE BEFORE -> Git
    # subprocess -> AFTER callbacks, against a synthetic file-only remote.
    qml = (ROOT / "tests/git/fixtures/GitJournalClientPullNative.qml").read_text()
    assert qml.count("// EXACT_PRODUCTION_CLIENT") == 1
    (scene / "pull.qml").write_text(qml.replace("// EXACT_PRODUCTION_CLIENT", mount.group()))
    git_env = dict(env, GIT_CONFIG_NOSYSTEM="1", GIT_CONFIG_GLOBAL=os.devnull,
                   GIT_ALLOW_PROTOCOL="file", GIT_CONFIG_COUNT="1",
                   GIT_CONFIG_KEY_0="core.hooksPath", GIT_CONFIG_VALUE_0=os.devnull, GIT_AUTHOR_NAME="Fixture",
                   GIT_COMMITTER_NAME="Fixture", GIT_AUTHOR_EMAIL="fixture@example.test",
                   GIT_COMMITTER_EMAIL="fixture@example.test", GIT_TERMINAL_PROMPT="0")

    def git(*args):
        return subprocess.check_output(["git", *map(str,args)], env=git_env,
                                       cwd=scratch, text=True).strip()

    remote, author, local = (scratch / x for x in ("remote.git", "author", "local"))
    git("init", "-q", "--bare", "-b", "main", remote)
    git("init", "-q", "-b", "main", author)
    git("-C", author, "commit", "-qm", "initial", "--allow-empty")
    git("-C", author, "push", "-q", remote, "main")
    git("clone", "-q", remote, local)
    git("-C", author, "commit", "-qm", "advance", "--allow-empty")
    git("-C", author, "push", "-q", remote, "main")
    assert git("-C", local, "rev-parse", "HEAD") != git("-C", author, "rev-parse", "HEAD")

    pull_env = dict(git_env, GIT_JOURNAL_FIXTURE_REPO=str(local))
    def verify_pull(mode, expected, fail=False, condition="", hooks=os.devnull, settings=None):
        r = subprocess.run(["qs", "-p", str(scene / "pull.qml"), "--no-color"],
                           cwd=scene, env=dict(settings or pull_env, GIT_JOURNAL_FIXTURE_VERIFY=mode,
                                               GIT_JOURNAL_FIXTURE_SAVE_FAIL="1" if fail else "0",
                                               GIT_JOURNAL_FIXTURE_CONDITION=condition, GIT_CONFIG_VALUE_0=str(hooks)),
                           text=True, capture_output=True, timeout=25)
        outcome = r.stdout + r.stderr
        print(outcome)
        assert r.returncode == 0 and expected in outcome
        assert not any(s in outcome for s in ("GIT_JOURNAL_CLIENT_PULL_FAIL", "TypeError:", "ReferenceError:"))
        directory = Path(re.search(r"GIT_JOURNAL_CLIENT_PULL_DATA (.+)", outcome).group(1))
        assert directory.is_relative_to(scratch / "XDG_DATA_HOME")
        return directory

    pull_data = verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS", condition="early")
    assert verify_pull("1", "GIT_JOURNAL_CLIENT_PULL_FRESH_REPLAY_PASS") == pull_data
    local_head = git("-C", local, "rev-parse", "HEAD")
    assert local_head == git("-C", author, "rev-parse", "HEAD")

    git("-C", author, "commit", "-qm", "must not be pulled", "--allow-empty")
    git("-C", author, "push", "-q", remote, "main")
    assert local_head != git("-C", author, "rev-parse", "HEAD")
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_SNAPSHOT_EPOCH_PASS", condition="snapshot-switch") == pull_data
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS", condition="switch") == pull_data
    assert git("-C", local, "rev-parse", "HEAD") == local_head
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS", condition="pull-mode-switch") == pull_data
    assert git("-C", local, "rev-parse", "HEAD") == local_head
    target = pull_data / "git-operation-journal-delta.json"
    sidecar = json.loads(target.read_text())
    cancellations = [r for r in sidecar["records"] if r["status"] == "FAILED"]
    assert len(cancellations) == 2 and all(r["repository"] == str(local) for r in cancellations)
    target.rename(pull_data / "disposable-first-pull-sidecar.json")
    target.mkdir()
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_SAVE_REFUSAL_PASS", fail=True) == pull_data
    assert git("-C", local, "rev-parse", "HEAD") == local_head

    target.rmdir()
    (pull_data / "disposable-first-pull-sidecar.json").rename(target)
    hooks = scratch / "fixture-hooks"
    hooks.mkdir()
    hook = hooks / "post-merge"
    # Drop the synthetic sidecar destination after Git mutates the worktree,
    # but retain the original bytes to verify that BEFORE was recorded exactly.
    import shlex
    hook.write_text("#!/bin/sh\nset -eu\nmv -- "
                    + shlex.quote(str(target)) + " " + shlex.quote(str(pull_data / "disposable-after-failed-sidecar.json"))
                    + "\nmkdir -- " + shlex.quote(str(target)) + "\n")
    hook.chmod(0o700)
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_AFTER_SAVE_REFUSAL_PASS",
                       condition="after-fail", hooks=hooks) == pull_data
    assert target.is_dir() and git("-C", local, "rev-parse", "HEAD") != local_head
    after_failed = json.loads((pull_data / "disposable-after-failed-sidecar.json").read_text())
    assert len([r for r in after_failed["records"] if r["status"] == "RUNNING"]) == 1

    # A distinct checkout and journal start at the same origin, then origin
    # advances. Prove real Fetch changes only tracking refs, never HEAD.
    fetch_local = scratch / "fetch-local"
    git("clone", "-q", remote, fetch_local)
    git("-C", author, "commit", "-qm", "fetch candidate", "--allow-empty")
    git("-C", author, "push", "-q", remote, "main")
    fetch_head = git("-C", fetch_local, "rev-parse", "HEAD")
    assert fetch_head == git("-C", fetch_local, "rev-parse", "origin/main")
    fetch_home = scratch / "XDG_DATA_HOME" / "fetch"
    fetch_home.mkdir(mode=0o700)
    fetch_env = dict(git_env, XDG_DATA_HOME=str(fetch_home),
                     GIT_JOURNAL_FIXTURE_REPO=str(fetch_local), GIT_JOURNAL_FIXTURE_ACTION="fetch")
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_SNAPSHOT_EPOCH_PASS",
                       condition="snapshot-switch", settings=fetch_env).is_relative_to(fetch_home)
    fetch_data = verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS",
                             condition="switch", settings=fetch_env)
    assert git("-C", fetch_local, "rev-parse", "origin/main") == fetch_head
    fetch_delta = fetch_data / "git-operation-journal-delta.json"
    cancelled = json.loads(fetch_delta.read_text())["records"]
    assert len(cancelled) == 1
    assert (cancelled[0]["kind"], cancelled[0]["status"], cancelled[0]["repository"]) == (
        "CONTROL/FETCH", "FAILED", str(fetch_local))
    fetch_delta.rename(fetch_data / "fixture-suspend-write.json")
    fetch_delta.mkdir()
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_SAVE_REFUSAL_PASS",
                       fail=True, settings=fetch_env) == fetch_data
    assert git("-C", fetch_local, "rev-parse", "origin/main") == fetch_head
    fetch_delta.rmdir()
    (fetch_data / "fixture-suspend-write.json").rename(fetch_delta)
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS", settings=fetch_env) == fetch_data
    assert verify_pull("1", "GIT_JOURNAL_CLIENT_PULL_FRESH_REPLAY_PASS", settings=fetch_env) == fetch_data
    assert git("-C", fetch_local, "rev-parse", "HEAD") == fetch_head
    fetched = git("-C", fetch_local, "rev-parse", "origin/main")
    assert fetched == git("-C", author, "rev-parse", "HEAD") and fetched != fetch_head
    git("-C", fetch_local, "remote", "set-url", "origin", str(scratch / "missing-remote.git"))
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_FETCH_FAILURE_PASS", condition="fetch-failure", settings=fetch_env) == fetch_data
    assert git("-C", fetch_local, "rev-parse", "HEAD") == fetch_head
    assert git("-C", fetch_local, "rev-parse", "origin/main") == fetched
    assert sorted((r["kind"], r["status"]) for r in json.loads(fetch_delta.read_text())["records"]) == [
        ("CONTROL/FETCH", "COMPLETE"), ("CONTROL/FETCH", "FAILED"), ("CONTROL/FETCH", "FAILED")]

    # The Pull button's distinct TRACK/CHECKOUT mode creates a tracking
    # branch and switches the worktree, against another isolated local clone.
    track_local = scratch / "track-local"
    git("clone", "-q", remote, track_local)
    git("-C", author, "switch", "-qc", "fixture-track")
    git("-C", author, "commit", "-qm", "new tracked HEAD", "--allow-empty")
    git("-C", author, "push", "-q", remote, "fixture-track")
    track_home = scratch / "XDG_DATA_HOME" / "track"
    track_home.mkdir(mode=0o700)
    track_env = dict(git_env, XDG_DATA_HOME=str(track_home),
                     GIT_JOURNAL_FIXTURE_REPO=str(track_local), GIT_JOURNAL_FIXTURE_ACTION="track-checkout")
    track_first_main = git("-C", track_local, "rev-parse", "HEAD")
    track_data = verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS",
                             condition="track-target-switch", settings=track_env)
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS",
                       condition="track-mode-switch", settings=track_env) == track_data
    assert git("-C", track_local, "branch", "--show-current") == "main"
    assert git("-C", track_local, "branch", "-a", "--list", "*fixture-track") == ""  # no Git fetch either
    track_delta = track_data / "git-operation-journal-delta.json"
    track_base = track_data / "git-operation-journal.json"
    track_rollover = json.loads(track_base.read_text())
    assert [(r["kind"], r["status"]) for r in track_rollover["entries"]] == [
        ("CONTROL/TRACK-CHECKOUT", "FAILED"), ("CONTROL/TRACK-CHECKOUT", "FAILED")]
    # After two cancelled attempts, preserve the validated base but fail the
    # second partition write. In-flight journal work must not dispatch Git
    # merely because its checkpoint durably reached disk before this error.
    track_delta.rename(track_data / "fixture-suspend-write.json")
    track_delta.mkdir()
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_SAVE_REFUSAL_PASS",
                       fail=True, settings=track_env) == track_data
    assert git("-C", track_local, "branch", "-a", "--list", "*fixture-track") == ""
    after_refusal = json.loads(track_base.read_text())
    assert after_refusal["checkpointGeneration"] == track_rollover["checkpointGeneration"] + 1
    assert [r["status"] for r in after_refusal["entries"]].count("RUNNING") == 1
    track_delta.rmdir()
    (track_data / "fixture-suspend-write.json").rename(track_delta)

    untracked = track_local / "do-not-lose.txt"
    untracked.write_text("disposable uncommitted work")
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_TRACK_REFUSED_PASS",
                       condition="track-dirty", settings=track_env) == track_data
    assert git("-C", track_local, "branch", "--show-current") == "main"
    assert untracked.read_text() == "disposable uncommitted work"
    untracked.unlink()
    assert git("-C", track_local, "branch", "--list", "fixture-track") == ""
    git("-C", track_local, "branch", "fixture-track", "HEAD")
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_TRACK_REFUSED_PASS",
                       condition="track-duplicate", settings=track_env) == track_data
    assert git("-C", track_local, "rev-parse", "fixture-track") == track_first_main
    git("-C", track_local, "branch", "-D", "fixture-track")
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_TRACK_REFUSED_PASS", condition="track-missing",
                       settings=dict(track_env, GIT_JOURNAL_FIXTURE_TRACK_TARGET="origin/absent")) == track_data
    assert git("-C", track_local, "branch", "--show-current") == "main"

    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS", settings=track_env) == track_data
    assert verify_pull("1", "GIT_JOURNAL_CLIENT_PULL_FRESH_REPLAY_PASS", settings=track_env) == track_data
    assert git("-C", track_local, "branch", "--show-current") == "fixture-track"
    assert git("-C", track_local, "rev-parse", "--abbrev-ref", "@{upstream}") == "origin/fixture-track"
    assert git("-C", track_local, "rev-parse", "HEAD") == git("-C", author, "rev-parse", "HEAD")
    assert git("-C", track_local, "rev-parse", "main") == track_first_main

    # Push only targets generated file endpoints. Force config and refs to
    # change from the native saved-BEFORE callback, while its receipt is pending.
    push_local, push_remote, push_redirect = (scratch / name for name in
        ("push-local", "push-origin.git", "push-redirect.git"))
    git("clone", "-q", "--bare", remote, push_remote)
    git("clone", "-q", "--bare", remote, push_redirect)
    git("clone", "-q", push_remote, push_local)
    original_tip = git("-C", push_local, "rev-parse", "main")
    git("-C", push_local, "switch", "-qc", "publish-source")
    git("-C", push_local, "commit", "-qm", "private push candidate", "--allow-empty")
    publish_tip = git("-C", push_local, "rev-parse", "HEAD")
    push_home = scratch / "XDG_DATA_HOME" / "push"
    push_home.mkdir(mode=0o700)
    push_env = dict(git_env, XDG_DATA_HOME=str(push_home),
                   GIT_JOURNAL_FIXTURE_REPO=str(push_local), GIT_JOURNAL_FIXTURE_ACTION="push",
                   GIT_JOURNAL_FIXTURE_REDIRECT=str(push_redirect),
                   GIT_JOURNAL_FIXTURE_PREVIOUS_OID=original_tip)
    push_data = verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS",
                            condition="push-target-switch", settings=push_env)
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_STALE_CANCEL_PASS",
                       condition="push-source-switch", settings=push_env) == push_data
    def assert_neither_remote_written():
        for endpoint in (push_remote, push_redirect):
            assert git("-C", endpoint, "for-each-ref", "--format=%(refname)", "refs/heads/publish-target", "refs/heads/wrong-target") == ""
            assert git("-C", endpoint, "rev-parse", "main") == original_tip
    assert_neither_remote_written()
    push_delta = push_data / "git-operation-journal-delta.json"
    push_delta.unlink()
    push_delta.mkdir()
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_SAVE_REFUSAL_PASS",
                       fail=True, settings=push_env) == push_data
    push_delta.rmdir()
    assert_neither_remote_written()
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PUSH_REFUSED_PASS",
                       condition="push-route-switch", settings=push_env) == push_data
    assert git("-C", push_local, "remote", "get-url", "--push", "origin") == str(push_redirect)
    assert_neither_remote_written()
    git("-C", push_local, "config", "--unset", "remote.origin.pushurl")
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PUSH_REFUSED_PASS",
                       condition="push-tip-switch", settings=push_env) == push_data
    assert git("-C", push_local, "rev-parse", "publish-source") == original_tip
    assert_neither_remote_written()
    git("-C", push_local, "update-ref", "refs/heads/publish-source", publish_tip, original_tip)
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PULL_NATIVE_PASS", settings=push_env) == push_data
    assert verify_pull("1", "GIT_JOURNAL_CLIENT_PULL_FRESH_REPLAY_PASS", settings=push_env) == push_data
    assert git("-C", push_remote, "rev-parse", "refs/heads/publish-target") == publish_tip
    assert git("-C", push_local, "rev-parse", "--abbrev-ref", "@{upstream}") == "origin/publish-target"
    assert git("-C", push_redirect, "for-each-ref", "--format=%(refname)", "refs/heads/publish-target") == ""
    assert git("-C", push_remote, "rev-parse", "main") == original_tip
    # A diverged upstream remains protected by ordinary Git non-FF rejection,
    # not silently force-pushed by the new fully qualified refspec.
    diverged_tip = git("-C", push_remote, "rev-parse", "refs/heads/fixture-track")
    git("-C", push_remote, "update-ref", "refs/heads/publish-target", diverged_tip, publish_tip)
    assert verify_pull("0", "GIT_JOURNAL_CLIENT_PUSH_REFUSED_PASS",
                       condition="push-diverged", settings=push_env) == push_data
    assert git("-C", push_remote, "rev-parse", "refs/heads/publish-target") == diverged_tip



print("Single-owner GitW native mount, journal receipts, and disk partitions: PASS")
