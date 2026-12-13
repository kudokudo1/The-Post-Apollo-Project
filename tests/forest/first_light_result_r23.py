"""R23 original fixed-public result custody.

The admission channel still carries only admission frames. The trusted
child records its provisional local commit in the original private scratch
after the provider direct child has retired. The root supervisor validates
the exact request/operation/attempt and complete original retirement before
copying to a separate sealed coordinator memfd. This is not an admission
issuer; no current callsite opens the original progression barrier.
"""
import fcntl
import hashlib
import json
import os
import re
import stat
import time

from first_light_hosted_r15 import require, _token
from first_light_provider_r14 import SCRATCH, run_public_turn
from first_light_trial_host import (LocalCommitReference, MODEL, PROMPT,
    NATIVE_MAX_REPLY_BYTES)
from h14d_resource_witness import PreparedTrial

NAME = "original-local-commit.json"
MAX_RESULT = 4096
_SEALS = (fcntl.F_SEAL_WRITE | fcntl.F_SEAL_GROW |
          fcntl.F_SEAL_SHRINK | fcntl.F_SEAL_SEAL)
_KEYS = {"token", "operation", "attempt", "session", "reply_turn",
         "revision", "history_sha256", "reply"}
def _hex(value, prefix="", count=32):
    return type(value) is str and re.fullmatch(
        re.escape(prefix) + "[0-9a-f]{%d}" % count, value) is not None


def _history(reply):
    return hashlib.sha256(json.dumps([
        {"role":"user","content":PROMPT},
        {"role":"assistant","content":reply}],
        ensure_ascii=True,separators=(",",":")).encode("ascii")).hexdigest()


def _validate(value, token):
    require(type(value) is dict and set(value) == _KEYS
            and value["token"] == _token(token)
            and _hex(value["operation"], "first-light-")
            and _hex(value["attempt"], "a_")
            and _hex(value["session"], "s_")
            and _hex(value["reply_turn"], "t_")
            and type(value["revision"]) is int and value["revision"] == 2
            and type(value["reply"]) is str and "\0" not in value["reply"]
            and 0 < len(value["reply"].encode("utf-8")) <= NATIVE_MAX_REPLY_BYTES
            and value["history_sha256"] == _history(value["reply"]),
            "R23_RESULT_BINDING")
    return value


def _encode(value):
    data = json.dumps(value, ensure_ascii=True, sort_keys=True,
                      separators=(",",":")).encode("ascii")
    require(0 < len(data) <= MAX_RESULT, "R23_RESULT_SIZE")
    return data


def _decode(raw, token):
    require(type(raw) is bytes and 0 < len(raw) <= MAX_RESULT,
            "R23_RESULT_SIZE")
    def pairs(items):
        obj = dict(items)
        require(len(obj) == len(items), "R23_RESULT_DUPLICATE")
        return obj
    value = json.loads(raw.decode("ascii"), object_pairs_hook=pairs)
    value = _validate(value, token)
    require(raw == _encode(value), "R23_RESULT_ENCODING")
    return value


def run_and_record(*, deadline_ns, control_fd, original_token):
    reply, ref = run_public_turn(deadline_ns=deadline_ns,
        control_fd=control_fd, original_token=original_token)
    require(type(ref) is LocalCommitReference
            and time.monotonic_ns() < deadline_ns, "R23_LOCAL_COMMIT")
    value = _validate({
        "token": original_token, "operation": ref.operation.operation_id,
        "attempt": ref.attempt_id, "session": ref.operation.context_ref.session_id,
        "reply_turn": ref.reply_turn_id, "revision": ref.committed_revision,
        "history_sha256": ref.history_digest, "reply": reply,
    }, original_token)
    # No output published to UI or coordinator here. The scratch file is
    # provisional same-UID data, not an independent kernel provenance proof.
    fd = os.open(SCRATCH / NAME, os.O_WRONLY | os.O_CREAT | os.O_EXCL |
                 os.O_NOFOLLOW | os.O_CLOEXEC, 0o600)
    try:
        data = _encode(value)
        require(os.write(fd, data) == len(data), "R23_RESULT_WRITE")
    finally:
        os.close(fd)


def read_retired_payload(exchange, trial, scratch_fd, audit):
    # Lazy import avoids dependency cycle with hosted unit construction.
    from first_light_supervisor_r17 import OriginalAdmissionExchange
    require(type(exchange) is OriginalAdmissionExchange
            and type(trial) is PreparedTrial
            and os.geteuid() == 0 and exchange._state == "GRANTED"
            and exchange._post is not None
            and exchange.original.status == 0
            and exchange.original.phase == "REAPED"
            and exchange.original.inner is trial.inner
            and type(audit) is dict and audit.get("status") == "RESOURCE_ENVELOPE_OBSERVED"
            and audit.get("accounting_scope") == "RETAINED_OUTER"
            and trial.outer.retirement_empty(), "R23_RETIREMENT_HOLD")
    original = exchange.original
    original._owner()
    directory = os.fstat(scratch_fd)
    require(stat.S_ISDIR(directory.st_mode) and directory.st_uid == exchange.uid
            and directory.st_gid == exchange.gid
            and stat.S_IMODE(directory.st_mode) == 0o700,
            "R23_SCRATCH_IDENTITY")
    fd = os.open(NAME, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK |
                 os.O_CLOEXEC, dir_fd=scratch_fd)
    try:
        info = os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and info.st_uid == exchange.uid
                and info.st_gid == exchange.gid and info.st_nlink == 1
                and stat.S_IMODE(info.st_mode) == 0o600
                and 0 < info.st_size <= MAX_RESULT, "R23_RESULT_FILE")
        raw = os.read(fd, MAX_RESULT+1)
        require(len(raw) == info.st_size and not os.read(fd,1),
                "R23_RESULT_SIZE")
    finally:
        os.close(fd)
    value = _decode(raw, exchange.token.hex())
    op, attempt = exchange._post
    require(value["operation"] == "first-light-"+op.hex()
            and value["attempt"] == "a_"+attempt.hex()
            and trial.outer.retirement_empty(), "R23_RESULT_ORIGINAL")
    return value


def new_result_fd():
    fd = os.memfd_create("forest-first-light-result",
                          os.MFD_CLOEXEC | os.MFD_ALLOW_SEALING)
    try:
        os.fchmod(fd, 0o600)
        verify_result_fd(fd, fresh=True)
        return fd
    except BaseException:
        os.close(fd)
        raise


def verify_result_fd(fd, *, fresh):
    info = os.fstat(fd)
    require(stat.S_ISREG(info.st_mode) and info.st_uid == os.geteuid() == 0
            and stat.S_IMODE(info.st_mode) == 0o600 and info.st_nlink == 0
            and os.readlink("/proc/self/fd/%d" % fd)
                == "/memfd:forest-first-light-result (deleted)"
            and not os.get_inheritable(fd), "R23_RESULT_HANDLE")
    seals = fcntl.fcntl(fd, fcntl.F_GET_SEALS)
    if fresh:
        require(seals == 0 and info.st_size == 0, "R23_RESULT_NOT_FRESH")
    else:
        require(seals == _SEALS and 0 < info.st_size <= MAX_RESULT,
                "R23_RESULT_UNSEALED")


def seal_result(fd, value):
    verify_result_fd(fd, fresh=True)
    data = _encode(_validate(value, value["token"]))
    require(os.pwrite(fd, data, 0) == len(data), "R23_RESULT_WRITE")
    fcntl.fcntl(fd, fcntl.F_ADD_SEALS, _SEALS)
    verify_result_fd(fd, fresh=False)


def read_sealed_result(fd, *, token):
    verify_result_fd(fd, fresh=False)
    return _decode(os.pread(fd, MAX_RESULT+1, 0), token)
