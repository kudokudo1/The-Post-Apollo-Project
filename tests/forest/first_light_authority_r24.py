"""R24 original operator dispatch and final independent verification join.

The only intended positive authority is a separately approved exact
manual GitHub-hosted workflow, not a caller boolean, source SHA alone,
child request, or default host path. No actual dispatch is performed
by this module. Missing Spirit observers always refuse.
"""
from dataclasses import dataclass
import fcntl
import hashlib
import json
import os
import re
import select
import stat
import time

from first_light_hosted_r15 import require, _token
from first_light_trial_host import MODEL, PROMPT, ENDPOINT, NUM_CTX, MAX_PREDICT, prepare_chat_request
import h14d_gated_isolation as spirit
from h14d_runtime_gate_r13 import GatedOriginal

REPOSITORY = "kudokudo1/The-Post-Apollo-Project"
OPERATOR = "kudokudo1"
DISPOSITION = "ONE_FIXED_PUBLIC_NATIVE_FIRST_LIGHT"
REVIEWED_BRANCH_PREFIX = "forest/first-light-reviewed/"
_SEALS = fcntl.F_SEAL_WRITE | fcntl.F_SEAL_GROW | fcntl.F_SEAL_SHRINK | fcntl.F_SEAL_SEAL
_NAME = "forest-first-light-disposition"
_KEYS = {"token","reviewed_sha","run_id","repository","actor","disposition","request_sha256"}


def _digest():
    return prepare_chat_request(model=MODEL,
        messages=[{"role":"user","content":PROMPT}], endpoint=ENDPOINT,
        num_ctx=NUM_CTX, max_predict=MAX_PREDICT).body_sha256


def reviewed_ref(reviewed_sha):
    """Exact self-identifying snapshot branch, not a permission token."""
    require(type(reviewed_sha) is str
            and re.fullmatch(r"[0-9a-f]{40}", reviewed_sha),
            "R24_DISPATCH_IDENTITY")
    return "refs/heads/" + REVIEWED_BRANCH_PREFIX + reviewed_sha


def validate_dispatch(event, *, reviewed_sha, run_id, actor, triggering_actor):
    """Validate the fixed workflow's exact operator event; no generic API."""
    require(type(event) is dict and type(reviewed_sha) is str
            and re.fullmatch(r"[0-9a-f]{40}", reviewed_sha)
            and type(run_id) is str and re.fullmatch(r"[1-9][0-9]{0,19}", run_id)
            and actor == triggering_actor == OPERATOR,
            "R24_DISPATCH_IDENTITY")
    repository, sender, inputs = (event.get(k) for k in ("repository","sender","inputs"))
    require(type(repository) is dict and repository.get("full_name") == REPOSITORY
            and repository.get("private") is False
            and type(sender) is dict and sender.get("login") == OPERATOR
            and event.get("ref") in (reviewed_ref(reviewed_sha),
                                     REVIEWED_BRANCH_PREFIX + reviewed_sha)
            and type(inputs) is dict and inputs == {
                "reviewed_sha": reviewed_sha, "disposition": DISPOSITION},
            "R24_DISPATCH_EVENT")
    return {"reviewed_sha":reviewed_sha,"run_id":run_id,"repository":REPOSITORY,
            "actor":OPERATOR,"disposition":DISPOSITION,"request_sha256":_digest()}


def _encode(value):
    return json.dumps(value, sort_keys=True, separators=(",",":"), ensure_ascii=True).encode("ascii")


def _validate(value, token):
    require(type(value) is dict and set(value) == _KEYS
            and value["token"] == _token(token)
            and type(value["reviewed_sha"]) is str
            and re.fullmatch(r"[0-9a-f]{40}", value["reviewed_sha"])
            and type(value["run_id"]) is str
            and re.fullmatch(r"[1-9][0-9]{0,19}", value["run_id"])
            and value["repository"] == REPOSITORY and value["actor"] == OPERATOR
            and value["disposition"] == DISPOSITION
            and value["request_sha256"] == _digest(), "R24_DISPOSITION_BINDING")
    return value


def new_disposition(token, *, event, reviewed_sha, run_id, actor, triggering_actor):
    require(os.geteuid() == 0, "R24_COORDINATOR")
    value = validate_dispatch(event, reviewed_sha=reviewed_sha, run_id=run_id,
        actor=actor, triggering_actor=triggering_actor)
    value["token"] = _token(token)
    fd = os.memfd_create(_NAME, os.MFD_CLOEXEC | os.MFD_ALLOW_SEALING)
    try:
        os.fchmod(fd, 0o600)
        data = _encode(value)
        require(os.write(fd,data) == len(data), "R24_DISPOSITION_WRITE")
        fcntl.fcntl(fd, fcntl.F_ADD_SEALS, _SEALS)
        read_disposition(fd,token=token)
        return fd
    except BaseException:
        os.close(fd)
        raise


def read_disposition(fd, *, token):
    info = os.fstat(fd)
    require(os.geteuid() == 0 and info.st_uid == 0
            and stat.S_ISREG(info.st_mode) and info.st_nlink == 0
            and stat.S_IMODE(info.st_mode) == 0o600
            and not os.get_inheritable(fd)
            and os.readlink("/proc/self/fd/%d" % fd) == "/memfd:"+_NAME+" (deleted)"
            and fcntl.fcntl(fd, fcntl.F_GET_SEALS) == _SEALS
            and 0 < info.st_size <= 2048, "R24_DISPOSITION_HANDLE")
    raw = os.pread(fd,2049,0)
    value = _validate(json.loads(raw.decode("ascii")), token)
    require(len(raw) == info.st_size and raw == _encode(value), "R24_DISPOSITION_ENCODING")
    return value


def require_spirit_observers():
    """No compatibility shim or Runtime self-approval for missing Spirit code."""
    require(callable(getattr(spirit,"verify_restricted_root",None))
            and callable(getattr(spirit,"verify_current_post_isolation",None)),
            "R24_SPIRIT_OBSERVERS_HOLD")


class HostedGrantPolicy:
    """One original, retained independent disposition and Spirit readbacks."""
    def __init__(self, original, inp, device_profile):
        require(type(original) is GatedOriginal and os.geteuid() == 0
                and original.phase == "SETUP_COMPLETE"
                and inp.disposition_fd is not None, "R24_GRANT_POLICY")
        self.original = original
        self.inp = inp
        self.runtime_fd = inp.runtime_fd
        self.device_profile = device_profile
        self.disposition = read_disposition(inp.disposition_fd, token=inp.token)
        self._arm_checked = False

    def check_live(self):
        self.original._owner()
        self.inp.check_live()
        require(read_disposition(self.inp.disposition_fd,token=self.inp.token)
                    == self.disposition, "R24_DISPOSITION_CHANGED")

    def verify_before_arm(self):
        require(not self._arm_checked and self.original.phase == "SETUP_COMPLETE",
                "R24_ARM_POLICY")
        self.check_live()
        require_spirit_observers()
        i = self.inp
        spirit.verify_restricted_root(self.original, root_fd=i.root_fd,
            host_mount_fd=i.host_mount_fd, runtime_fd=i.runtime_fd,
            models_fd=i.models_fd, source_fd=i.source_fd, uid=i.uid, gid=i.gid)
        self.check_live()
        require(time.monotonic_ns() < self.original.prefix_ns, "R24_PREFIX_EXPIRED")
        self._arm_checked = True

    def verify_before_post(self):
        require(self._arm_checked and self.original.phase == "RELEASE_SPENT",
                "R24_POST_POLICY")
        self.check_live()
        require_spirit_observers()
        i = self.inp
        spirit.verify_current_post_isolation(self.original,
            root_fd=i.root_fd, host_net_fd=i.host_net_fd,
            host_mount_fd=i.host_mount_fd, runtime_fd=i.runtime_fd,
            models_fd=i.models_fd, source_fd=i.source_fd, uid=i.uid, gid=i.gid,
            device_profile=self.device_profile)
        self.check_live()
        require(time.monotonic_ns() < self.original.stop_ns, "R24_POST_EXPIRED")
