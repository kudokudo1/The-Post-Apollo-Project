"""R41a fixed-public Fedora local coordinator.

Invoke explicitly as trusted root from an independently reviewed, root-owned
immutable source snapshot, never sudo a mutable checkout. No installer,
persistent service, generic prompt, protected recipient or model fallback.
The unprivileged Git checkout is only a source of independently verified
Git objects. A failed original is not retried; its private base is retained.
"""
import os
from pathlib import Path
import re
import stat
import sys

_LAUNCHER_ROOT = Path("/var/lib/forest-local-launcher")


def _trusted_snapshot():
    # Check the trusted bootstrap location before adding any repo imports.
    # Root's explicit review/installation of this bootstrap is a prerequisite.
    here = Path(__file__)
    root = here.parents[2]
    if (not sys.flags.isolated or not sys.dont_write_bytecode
            or os.getresuid() != (0,0,0)
            or root.parent != _LAUNCHER_ROOT
            or not re.fullmatch(r"[0-9a-f]{40}", root.name)
            or here != root / "tests/forest/first_light_local_launcher.py"):
        raise SystemExit("LOCAL_FIRST_LIGHT_TRUSTED_SOURCE_REQUIRED")
    def check(path, directory):
        s = path.lstat()
        if (s.st_uid != 0 or s.st_mode & 0o022
                or not (stat.S_ISDIR(s.st_mode) if directory else stat.S_ISREG(s.st_mode))
                or (not directory and s.st_nlink != 1)):
            raise SystemExit("LOCAL_FIRST_LIGHT_TRUSTED_SOURCE_REQUIRED")
    for path in (root, *root.parents):
        check(path, True)
    for area in ("tests", "scripts"):
        check(root/area, True)
        directory = root/area/"forest"
        check(directory, True)
        for path in directory.iterdir():
            # No packages, pycache, extension modules or alternate import
            # paths in the reviewed launcher snapshot.
            if path.suffix != ".py":
                raise SystemExit("LOCAL_FIRST_LIGHT_TRUSTED_SOURCE_REQUIRED")
            check(path, False)
    return root


if __name__ == "__main__":
    TRUSTED_ROOT = _trusted_snapshot()
    sys.path.insert(0, str(TRUSTED_ROOT/"tests/forest"))

from contextlib import ExitStack
from dataclasses import replace
import fcntl
import grp
import json
import pwd
import secrets
import threading
import time

from first_light_hosted_r15 import require, _base, _id, retain_local_unit_inputs, stage
from first_light_provider_r14 import LocalProviderPin
from first_light_coordinator_r21 import (
    _read_git, _source_entries, export_source, _uid_in_use, invoke_local_unit, PAYLOAD_UID)
from first_light_root_r19 import require_fedora_runtime
from first_light_local_authority import (
    DISPOSITION, DEVELOPMENT_DISPOSITION, new_local_disposition, verify_local_recipient)
from h14d_resource_witness import LOCAL_PROFILE, DEVELOPMENT_PROFILE
from first_light_diagnostics_r25 import emit, reason

_INSTALL = Path("/usr/local")
_STORE = Path("/var/lib/ollama/.ollama/models")
_LOCK = Path("/run/forest-local-first-light.lock")


def _verify_snapshot(snapshot, checkout, *, reviewed_sha, reader_uid, reader_gid):
    """All loaded local source must match the reviewed commit, not HEAD."""
    require(isinstance(snapshot,Path) and snapshot.name == reviewed_sha,
            "R41_SOURCE_SHA")
    files = _source_entries(_read_git(checkout, reader_uid=reader_uid,
                              reader_gid=reader_gid), reviewed_sha)
    actual = {str(p.relative_to(snapshot)) for area in ("tests","scripts")
              for p in (snapshot/area/"forest").iterdir()}
    require(actual == set(files), "R41_SOURCE_INVENTORY")
    for name, data in files.items():
        require((snapshot/name).read_bytes() == data, "R41_SOURCE_BYTES")


def _fixed_directory(path, *, allowed_owners):
    """Retain exact directory using no-follow, root/service-owned ancestors."""
    require(path.is_absolute(), "R41_SOURCE_PATH")
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
    fd = os.open("/", flags)
    try:
        for part in path.parts[1:]:
            next_fd = os.open(part, flags, dir_fd=fd)
            os.close(fd)
            fd = next_fd
            info = os.fstat(fd)
            require(info.st_uid in allowed_owners and not info.st_mode & 0o022,
                    "R41_SOURCE_DIRECTORY")
        return fd
    except BaseException:
        os.close(fd)
        raise


def _install_dir():
    # Silverblue's known /usr/local alias is permitted, not arbitrary
    # redirection into a user checkout or another installation.
    resolved = _INSTALL.resolve(strict=True)
    require(resolved in (_INSTALL, Path("/var/usrlocal")), "R41_INSTALL_PATH")
    return _fixed_directory(resolved, allowed_owners=(0,))


def _store_dir():
    uid = pwd.getpwnam("ollama").pw_uid
    require(uid != 0, "R41_STORE_OWNER")
    return _fixed_directory(_STORE, allowed_owners=(0,uid))


def _unused_payload():
    # No account creation, reconfiguration or adoption of a human account.
    for lookup in (pwd.getpwuid, grp.getgrgid):
        try:
            lookup(PAYLOAD_UID)
        except KeyError:
            continue
        raise ValueError("R41_PAYLOAD_ID_IN_USE")
    require(not _uid_in_use(PAYLOAD_UID), "R41_PAYLOAD_ID_IN_USE")


def _lock():
    fd=os.open(_LOCK,os.O_RDWR|os.O_CREAT|os.O_NOFOLLOW|os.O_CLOEXEC,0o600)
    try:
        info=os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and info.st_uid==0
                and info.st_nlink==1 and stat.S_IMODE(info.st_mode)==0o600,
                "R41_LOCAL_LOCK")
        fcntl.flock(fd,fcntl.LOCK_EX|fcntl.LOCK_NB)
        return fd
    except BaseException:
        os.close(fd)
        raise


def run(argv, *, snapshot):
    require(os.getresuid()==(0,0,0) and threading.active_count()==1
            and len(argv)==7, "R41_LOCAL_INVOCATION")
    disposition, sha, checkout, reader_uid, reader_gid, digest, size = argv
    require(disposition in (DISPOSITION, DEVELOPMENT_DISPOSITION) and re.fullmatch(r"[0-9a-f]{40}",sha)
            and all(re.fullmatch(r"[1-9][0-9]{0,9}",v)
                    for v in (reader_uid,reader_gid,size)), "R41_LOCAL_INVOCATION")
    development = disposition == DEVELOPMENT_DISPOSITION
    profile_options = {"resource_profile": DEVELOPMENT_PROFILE} if development else {}
    reader_uid,reader_gid=_id(int(reader_uid)),_id(int(reader_gid))
    pin=LocalProviderPin(digest,int(size))
    checkout=Path(checkout)
    require_fedora_runtime()
    _verify_snapshot(snapshot,checkout,reviewed_sha=sha,
                     reader_uid=reader_uid,reader_gid=reader_gid)
    with ExitStack() as stack:
        def keep(fd):
            stack.callback(os.close,fd)
            return fd
        # Explicit root invocation plus original foreground controlling tty
        # is the operator boundary. Never infer authority from SUDO_UID.
        recipient=keep(os.dup(1))
        pidfd=keep(os.pidfd_open(os.getpid()))
        keep(_lock())
        _unused_payload()
        token=secrets.token_hex(16)
        approval=keep(new_local_disposition(token,reviewed_sha=sha,
            local_pin=pin,uid=PAYLOAD_UID,gid=PAYLOAD_UID,
            recipient_fd=recipient,coordinator_pidfd=pidfd, **profile_options))
        def current():
            verify_local_recipient(approval,token=token,reviewed_sha=sha,
                local_pin=pin,uid=PAYLOAD_UID,gid=PAYLOAD_UID,
                recipient_fd=recipient,coordinator_pidfd=pidfd, **profile_options)
        current()
        base=_base(token)
        base.mkdir(mode=0o700)
        pointer=("LOCAL_FIRST_LIGHT_ORIGINAL "+token+"\n").encode("ascii")
        current()
        require(os.write(recipient,pointer)==len(pointer),"R41_RECIPIENT_WRITE")
        emit("SOURCE_EXPORT_BEGIN")
        export_source(base,checkout,reviewed_sha=sha,
                      reader_uid=reader_uid,reader_gid=reader_gid)
        emit("SOURCE_EXPORT_DONE")
        current()
        install,store=keep(_install_dir()),keep(_store_dir())
        emit("INPUT_SEAL_BEGIN")
        with retain_local_unit_inputs(token,install_fd=install,store_fd=store,
                expected_digest=pin.manifest_digest,expected_size=pin.model_size,
                deadline=time.monotonic()+stage.TOTAL_SECONDS,
                payload_uid=PAYLOAD_UID,payload_gid=PAYLOAD_UID) as inputs:
            emit("INPUT_SEAL_DONE")
            current()
            terminal=invoke_local_unit(replace(inputs,disposition_fd=approval),
                reviewed_sha=sha,recipient_fd=recipient,coordinator_pidfd=pidfd, **profile_options)
            require(terminal.exit_status==0 and terminal.empty_observed
                    and terminal.inference_verified and terminal.result is not None,
                    "R41_LOCAL_RESULT_HOLD")
            current()
            data=(json.dumps({"status":("LOCAL_FIRST_LIGHT_DEVELOPMENT_RESULT" if development
                                      else "LOCAL_FIRST_LIGHT_PUBLIC_RESULT"),
                **({"resource_profile": DEVELOPMENT_PROFILE, "heart_pressure_qualified": False}
                   if development else {}),
                "reviewed_sha":sha,"original_empty":True,"production_authority":False,
                "result":terminal.result},ensure_ascii=True,sort_keys=True)+"\n").encode("ascii")
            # One exact retained tty only, no stdout redirection or UI.
            require(os.write(recipient,data)==len(data),"R41_RECIPIENT_WRITE")


if __name__=="__main__":
    try:
        run(sys.argv[1:],snapshot=TRUSTED_ROOT)
    except Exception as exc:
        emit(reason(exc),failure=True)
        raise SystemExit(2)
