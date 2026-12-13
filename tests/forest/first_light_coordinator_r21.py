"""R21 original external hosted coordinator preparation.

No CLI, workflow dispatch, account creation, native permission or final
grant. Exact reviewed source is exported from Git objects, not a dirty
checkout. One separately disposed staging run is required; never reuse
a prior artifact directory or activate a production service.
"""
from contextlib import contextmanager
import hashlib
import os
from pathlib import Path
import re
import select
import signal
import stat
import subprocess
import threading
import time

from first_light_hosted_r15 import (
    require, _base, _token, _id, stage_same_run, retain_unit_inputs,
    unit_argv, stage,
)
from h14d_runtime_gate_r13 import _close_except

_SHA = re.compile(r"[0-9a-f]{40}\Z")
_NAME = re.compile(rb"[A-Za-z0-9_.-]{1,128}\Z")
MAX_OBJECT = 2 * 1024 * 1024
MAX_SOURCE = 16 * 1024 * 1024
MAX_FILES = 256
GIT = "/usr/bin/git"
STAGE_UID = 31000
PAYLOAD_UID = 31001
HOST_KEYS = ("RUNNER_ENVIRONMENT", "RUNNER_ARCH", "ImageOS", "ImageVersion",
             "GITHUB_ACTIONS", "GITHUB_EVENT_NAME", "GITHUB_RUN_ATTEMPT")


def _git_digest(kind, raw):
    return hashlib.sha1(kind.encode("ascii") + b" " +
                        str(len(raw)).encode("ascii") + b"\0" + raw).hexdigest()


def _checked_object(kind, oid, raw):
    require(type(oid) is str and _SHA.fullmatch(oid)
            and type(raw) is bytes and len(raw) <= MAX_OBJECT
            and _git_digest(kind, raw) == oid, "R21_SOURCE_OBJECT")
    return raw


def _tree(raw):
    """Parse Git's actual raw tree entries, with no shell/text filename split."""
    entries = {}
    while raw:
        head, sep, tail = raw.partition(b"\0")
        require(bool(sep) and len(tail) >= 20, "R21_TREE_FORMAT")
        mode, space, name = head.partition(b" ")
        require(space == b" " and mode in (b"40000", b"100644", b"100755",
                                           b"120000", b"160000")
                and name and b"/" not in name and name not in (b".", b"..")
                and name not in entries, "R21_TREE_ENTRY")
        entries[name] = (mode, tail[:20].hex())
        raw = tail[20:]
    return entries


def _source_entries(read, sha):
    """Find exact direct Python files via verified commit/tree/blob hashes."""
    commit = _checked_object("commit", sha, read("commit", sha))
    first = commit.split(b"\n", 1)[0]
    require(re.fullmatch(rb"tree [0-9a-f]{40}", first), "R21_SOURCE_COMMIT")
    root_oid = first[5:].decode("ascii")
    root = _tree(_checked_object("tree", root_oid, read("tree", root_oid)))
    result = {}
    total = 0
    for area in (b"scripts", b"tests"):
        mode, oid = root.get(area, (None, None))
        require(mode == b"40000", "R21_SOURCE_TREE")
        parent = _tree(_checked_object("tree", oid, read("tree", oid)))
        mode, oid = parent.get(b"forest", (None, None))
        require(mode == b"40000", "R21_SOURCE_TREE")
        forest = _tree(_checked_object("tree", oid, read("tree", oid)))
        for name, (mode, oid) in sorted(forest.items()):
            if not name.endswith(b".py"):
                continue
            require(mode == b"100644" and _NAME.fullmatch(name)
                    and len(result) < MAX_FILES, "R21_SOURCE_FILE")
            data = _checked_object("blob", oid, read("blob", oid))
            total += len(data)
            require(total <= MAX_SOURCE, "R21_SOURCE_LIMIT")
            result[(area + b"/forest/" + name).decode("ascii")] = data
    require(all(name in result for name in (
        "tests/forest/first_light_supervisor_r20.py",
        "tests/forest/first_light_hosted_r15.py",
        "scripts/forest/first_light_trial_host.py")), "R21_SOURCE_REQUIRED")
    return result


def _read_git(checkout, *, reader_uid, reader_gid):
    # The runner checkout is not trusted as root configuration. Git executes
    # under its existing nonroot reader UID with a fixed clean environment;
    # only independently hash-verified object bytes cross back to root.
    require(isinstance(checkout, Path) and checkout.is_absolute()
            and not checkout.is_symlink()
            and checkout.stat().st_uid == reader_uid
            and reader_uid != 0 and reader_gid != 0
            and not (checkout / ".git").is_symlink()
            and (checkout / ".git").is_dir(), "R21_CHECKOUT")
    env = {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8",
           "HOME": "/nonexistent", "GIT_CONFIG_NOSYSTEM": "1",
           "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_NO_REPLACE_OBJECTS": "1"}
    def read(kind, oid):
        require(kind in ("commit", "tree", "blob") and _SHA.fullmatch(oid),
                "R21_SOURCE_OBJECT")
        args = [GIT, "--no-replace-objects", "--git-dir=" + str(checkout / ".git"),
                "cat-file"]
        options = dict(stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            stdout=subprocess.PIPE, env=env, cwd="/", close_fds=True,
            user=reader_uid, group=reader_gid, extra_groups=[], timeout=5,
            check=True)
        raw_size = subprocess.run(args + ["-s", oid], **options).stdout
        require(re.fullmatch(rb"[0-9]{1,8}\n", raw_size)
                and int(raw_size) <= MAX_OBJECT, "R21_SOURCE_LIMIT")
        data = subprocess.run(args + [kind, oid], **options).stdout
        require(len(data) == int(raw_size), "R21_SOURCE_OBJECT")
        return data
    return read


def export_source(base, checkout, *, reviewed_sha, reader_uid, reader_gid):
    """Export exclusively into the fresh private root-owned coordinator base."""
    require(os.geteuid() == 0 and _SHA.fullmatch(reviewed_sha)
            and base.stat().st_uid == 0
            and stat.S_IMODE(base.stat().st_mode) == 0o700
            and not base.is_symlink(), "R21_SOURCE_OWNER")
    files = _source_entries(_read_git(checkout, reader_uid=reader_uid,
                                     reader_gid=reader_gid), reviewed_sha)
    source = base / "source"
    source.mkdir(mode=0o755)
    for name, data in files.items():
        target = source / name
        target.parent.mkdir(parents=True, mode=0o755, exist_ok=True)
        fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL |
                     os.O_NOFOLLOW | os.O_CLOEXEC, 0o444)
        with os.fdopen(fd, "wb") as out:
            out.write(data)
            os.fchmod(out.fileno(), 0o444)
    for directory, _, _ in os.walk(source, topdown=False):
        os.chmod(directory, 0o555)
    return source


def _host_env(values):
    require(type(values) is dict and set(values) == set(HOST_KEYS)
            and all(type(v) is str for v in values.values())
            and values["RUNNER_ENVIRONMENT"] == "github-hosted"
            and values["RUNNER_ARCH"] == "X64"
            and values["ImageOS"] == "ubuntu24"
            and re.fullmatch(r"[0-9.]+", values["ImageVersion"])
            and values["GITHUB_ACTIONS"] == "true"
            and values["GITHUB_EVENT_NAME"] == "workflow_dispatch"
            and values["GITHUB_RUN_ATTEMPT"] == "1", "R21_HOST_SCOPE")
    return {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8", **values}


def _uid_in_use(uid, *, exclude=()):
    # Dedicated UID must not be shared with another host process. This
    # inventory is a refusal check, not protection against hostile host root.
    for name in os.listdir("/proc"):
        if not name.isdecimal() or int(name) in exclude:
            continue
        try:
            raw = (Path("/proc") / name / "status").read_bytes()
        except FileNotFoundError:
            continue
        match = re.search(rb"^Uid:\s+([0-9]+)\s+([0-9]+)\s+([0-9]+)\s+([0-9]+)$",
                          raw, re.M)
        require(match is not None, "R21_UID_INVENTORY")
        if uid in map(int, match.groups()):
            return True
    return False


def _stage_child(directory, env):
    os.setsid()
    # Enter before dropping privilege: the private root parent is 0700.
    os.chdir(directory)
    null = os.open("/dev/null", os.O_RDWR | os.O_CLOEXEC)
    try:
        for fd in (0, 1, 2):
            os.dup2(null, fd)
    finally:
        if null > 2:
            os.close(null)
    _close_except({0, 1, 2})
    os.setgroups([])
    os.setresgid(STAGE_UID, STAGE_UID, STAGE_UID)
    os.setresuid(STAGE_UID, STAGE_UID, STAGE_UID)
    os.environ.clear()
    os.environ.update(env)
    stage_same_run(Path("."))


def stage_original(base, metadata):
    """Run only one already separately authorized public artifact stage.

    Retain original PID until exit, group cancellation on timeout, and
    verify dedicated UID empty before ownership transfer. No stage retry.
    No CLI or workflow uses this candidate yet.
    """
    require(os.geteuid() == 0 and threading.active_count() == 1
            and not _uid_in_use(STAGE_UID) and not _uid_in_use(PAYLOAD_UID),
            "R21_STAGE_OWNER")
    env = _host_env(metadata)
    directory = base / "stage"
    directory.mkdir(mode=0o700)
    os.chown(directory, STAGE_UID, STAGE_UID)
    deadline = time.monotonic() + stage.TOTAL_SECONDS + 10
    pid = os.fork()
    if pid == 0:
        try:
            _stage_child(directory, env)
            os._exit(0)
        except BaseException:
            os._exit(2)
    pidfd = None
    try:
        pidfd = os.pidfd_open(pid)
        require(bool(select.select([pidfd], [], [], max(0, deadline-time.monotonic()))[0]),
                "R21_STAGE_TIMEOUT")
        # Observe without reaping first so the original PID/PGID cannot be
        # reused while verifying its dedicated stage descendants.
        result = os.waitid(os.P_PID, pid, os.WEXITED | os.WNOWAIT)
        require(result.si_code == os.CLD_EXITED and result.si_status == 0
                and not _uid_in_use(STAGE_UID, exclude=(pid,)),
                "R21_STAGE_FAILED")
    except BaseException:
        # The unreaped leader still owns its PID. Never kill a foreign
        # process group. Unknown remaining stage occupancy forbids sealing.
        try:
            if os.getpgid(pid) == pid:
                os.killpg(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            if pidfd is not None:
                signal.pidfd_send_signal(pidfd, signal.SIGKILL)
            else:
                os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        raise
    finally:
        if pidfd is not None:
            os.close(pidfd)
        # A stuck original must not be classified as safely retired.
        end = time.monotonic() + 2
        while True:
            waited, _ = os.waitpid(pid, os.WNOHANG)
            if waited == pid:
                break
            require(time.monotonic() < end, "R21_STAGE_RETIREMENT_UNKNOWN")
            time.sleep(0.02)
    require(not _uid_in_use(STAGE_UID), "R21_STAGE_RETIREMENT_UNKNOWN")


@contextmanager
def prepare_coordinator(*, token, reviewed_sha, checkout, reader_uid,
                        reader_gid, metadata):
    """Original fresh coordinator preparation, no actual unit invocation.

    Invocation requires separately approved actual-run disposition; source
    SHA identifies bytes, not permission. Retain original base on any
    uncertainty, never delete or retry automatically.
    """
    require(os.geteuid() == 0 and threading.active_count() == 1,
            "R21_COORDINATOR")
    _host_env(metadata)
    require(type(reviewed_sha) is str and _SHA.fullmatch(reviewed_sha),
            "R21_SOURCE_COMMIT")
    base = _base(_token(token))
    base.mkdir(mode=0o700)
    export_source(base, checkout, reviewed_sha=reviewed_sha,
                  reader_uid=reader_uid, reader_gid=reader_gid)
    stage_original(base, metadata)
    with retain_unit_inputs(token, staging_uid=STAGE_UID,
                            payload_uid=PAYLOAD_UID, payload_gid=PAYLOAD_UID) as inputs:
        # Caller retains this context through original systemd unit terminal
        # disposition; no root-path fallback or second stage is permitted.
        yield inputs, unit_argv(inputs)
