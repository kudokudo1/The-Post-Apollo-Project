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
from first_light_provider_r14 import (SCRATCH, run_public_turn,
    run_local_public_turn, LocalProviderPin)
from first_light_trial_host import (LocalCommitReference, MODEL, PROMPT,
    NATIVE_MAX_REPLY_BYTES, CHERRY_DESKTOP_PROFILE, ENDPOINT, prepare_chat_request)
from h14d_resource_witness import PreparedTrial, LOCAL_PROFILE, DEVELOPMENT_PROFILE, LOCAL_PROFILES

NAME = "original-local-commit.json"
MAX_RESULT = 4096
_SEALS = (fcntl.F_SEAL_WRITE | fcntl.F_SEAL_GROW |
          fcntl.F_SEAL_SHRINK | fcntl.F_SEAL_SEAL)
_KEYS = {"token", "operation", "attempt", "session", "reply_turn",
         "revision", "history_sha256", "reply"}
_HOSTED_MEMFD = "forest-first-light-result"
_LOCAL_MEMFD = "forest-cherry-local-result"


def _local_fields(pin):
    require(type(pin) is LocalProviderPin, "R38B_LOCAL_PIN")
    profile = CHERRY_DESKTOP_PROFILE
    request = prepare_chat_request(model=profile.model,
        messages=[{"role":"user","content":PROMPT}], endpoint=ENDPOINT,
        num_ctx=profile.num_ctx, max_predict=profile.max_predict)
    return {"model":profile.model, "manifest_sha256":pin.manifest_digest,
            "model_size":pin.model_size, "request_sha256":request.body_sha256}


def _hex(value, prefix="", count=32):
    return type(value) is str and re.fullmatch(
        re.escape(prefix) + "[0-9a-f]{%d}" % count, value) is not None


def _history(reply):
    return hashlib.sha256(json.dumps([
        {"role":"user","content":PROMPT},
        {"role":"assistant","content":reply}],
        ensure_ascii=True,separators=(",",":")).encode("ascii")).hexdigest()


def _validate(value, token, *, local_pin=None):
    local = {} if local_pin is None else _local_fields(local_pin)
    require(type(value) is dict and set(value) == (_KEYS | local.keys())
            and all(value[key] == expected and type(value[key]) is type(expected)
                    for key, expected in local.items())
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


def _decode(raw, token, *, local_pin=None):
    require(type(raw) is bytes and 0 < len(raw) <= MAX_RESULT,
            "R23_RESULT_SIZE")
    def pairs(items):
        obj = dict(items)
        require(len(obj) == len(items), "R23_RESULT_DUPLICATE")
        return obj
    value = json.loads(raw.decode("ascii"), object_pairs_hook=pairs)
    value = _validate(value, token, local_pin=local_pin)
    require(raw == _encode(value), "R23_RESULT_ENCODING")
    return value


def run_and_record(*, deadline_ns, control_fd, original_token):
    reply, ref = run_public_turn(deadline_ns=deadline_ns,
        control_fd=control_fd, original_token=original_token)
    _record_commit(reply, ref, deadline_ns=deadline_ns, original_token=original_token)


def run_local_and_record(*, deadline_ns, control_fd, original_token, local_pin):
    """Local child writes only provisional evidence after provider retirement.

    No root result sealing or caller delivery occurs here. The independent
    local supervisor must still authorize and retire the entire original.
    """
    _local_fields(local_pin)
    reply, ref = run_local_public_turn(deadline_ns=deadline_ns,
        control_fd=control_fd, original_token=original_token, local_pin=local_pin)
    _record_commit(reply, ref, deadline_ns=deadline_ns,
                   original_token=original_token, local_pin=local_pin)


def _record_commit(reply, ref, *, deadline_ns, original_token, local_pin=None):
    require(type(ref) is LocalCommitReference
            and time.monotonic_ns() < deadline_ns, "R23_LOCAL_COMMIT")
    value = _validate({
        "token": original_token, "operation": ref.operation.operation_id,
        "attempt": ref.attempt_id, "session": ref.operation.context_ref.session_id,
        "reply_turn": ref.reply_turn_id, "revision": ref.committed_revision,
        "history_sha256": ref.history_digest, "reply": reply,
        **({} if local_pin is None else _local_fields(local_pin)),
    }, original_token, local_pin=local_pin)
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
    from first_light_supervisor_r17 import OriginalAdmissionExchange
    require(type(exchange) is OriginalAdmissionExchange
            and type(audit) is dict and "resource_profile" not in audit,
            "R23_RETIREMENT_HOLD")
    return _read_retired(exchange, trial, scratch_fd, audit)


def read_local_retired_payload(exchange, trial, scratch_fd, audit, *, local_pin,
                               resource_profile=LOCAL_PROFILE):
    """Local response evidence; requires the original local grant and retirement.

    Uses the same retained scope evidence contract. A future independent
    local Heart policy must actually produce the audit; this is not an
    issuer, resource-profile qualification, or a recipient authorization.
    """
    from first_light_supervisor_r17 import LocalOriginalAdmissionExchange
    fields = _local_fields(local_pin)
    require(type(exchange) is LocalOriginalAdmissionExchange
            and exchange.digest.hex() == fields["request_sha256"]
            and resource_profile in LOCAL_PROFILES
            and type(audit) is dict and audit.get("resource_profile") == resource_profile
            and (resource_profile != DEVELOPMENT_PROFILE or (
                audit.get("heart_pressure_qualified") is False
                and exchange.original._resource_profile == resource_profile
                and trial.outer.profile == trial.inner.profile == resource_profile)),
            "R23_RETIREMENT_HOLD")
    return _read_retired(exchange, trial, scratch_fd, audit, local_pin=local_pin)


def _read_retired(exchange, trial, scratch_fd, audit, *, local_pin=None):
    require(type(trial) is PreparedTrial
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
    value = _decode(raw, exchange.token.hex(), local_pin=local_pin)
    op, attempt = exchange._post
    require(value["operation"] == "first-light-"+op.hex()
            and value["attempt"] == "a_"+attempt.hex()
            and trial.outer.retirement_empty(), "R23_RESULT_ORIGINAL")
    return value


def new_result_fd():
    return _new_result_fd(_HOSTED_MEMFD)


def new_local_result_fd():
    return _new_result_fd(_LOCAL_MEMFD)


def _new_result_fd(name):
    fd = os.memfd_create(name, os.MFD_CLOEXEC | os.MFD_ALLOW_SEALING)
    try:
        os.fchmod(fd, 0o600)
        _verify_result_fd(fd, fresh=True, name=name)
        return fd
    except BaseException:
        os.close(fd)
        raise


def verify_result_fd(fd, *, fresh):
    _verify_result_fd(fd, fresh=fresh, name=_HOSTED_MEMFD)


def verify_local_result_fd(fd, *, fresh):
    _verify_result_fd(fd, fresh=fresh, name=_LOCAL_MEMFD)


def _verify_result_fd(fd, *, fresh, name):
    info = os.fstat(fd)
    require(stat.S_ISREG(info.st_mode) and info.st_uid == os.geteuid() == 0
            and stat.S_IMODE(info.st_mode) == 0o600 and info.st_nlink == 0
            and os.readlink("/proc/self/fd/%d" % fd)
                == "/memfd:" + name + " (deleted)"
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



def seal_local_result(fd, value, *, local_pin):
    """Seal verified local result bytes, never a hosted result or grant."""
    _local_fields(local_pin)
    verify_local_result_fd(fd, fresh=True)
    data = _encode(_validate(value, value["token"], local_pin=local_pin))
    require(os.pwrite(fd, data, 0) == len(data), "R23_RESULT_WRITE")
    fcntl.fcntl(fd, fcntl.F_ADD_SEALS, _SEALS)
    verify_local_result_fd(fd, fresh=False)


def read_local_sealed_result(fd, *, token, local_pin):
    _local_fields(local_pin)
    verify_local_result_fd(fd, fresh=False)
    return _decode(os.pread(fd, MAX_RESULT+1, 0), token, local_pin=local_pin)
