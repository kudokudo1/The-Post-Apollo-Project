"""Fixed public First Light provider lifecycle inside the reviewed payload.

No CLI, automatic admission, acquisition, shared service reuse or fallback.
Call only from the original independently admitted gated payload after
Spirit/Heart pre-progression verification. The outer watchdog owns scope
retirement; this module owns only its direct provider and local B3 result.
"""
from contextlib import contextmanager
import http.client
import hashlib
import json
import os
from pathlib import Path
import signal
import socket
import stat
import subprocess
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
from first_light_trial_host import HostedOriginalAdmission, RealLocalTrialHost, MODEL, PROMPT
from first_light_materialize_r12 import BINARY_SHA, RUNNER_MEMBER
from first_light_stage1 import MANIFEST_SHA, MANIFEST_LIMIT, CHUNK

RUNTIME = Path("/run/forest-first-light/runtime")
MODELS = Path("/run/forest-first-light/models")
SCRATCH = Path("/run/forest-first-light/scratch")
BINARY = RUNTIME / "bin/ollama"
RUNNER = RUNTIME / RUNNER_MEMBER
MANIFEST = MODELS / "manifests/registry.ollama.ai/library/granite3.3/2b"
ENDPOINT = "http://127.0.0.1:11434"
VERSION = "0.32.14"
MAX_METADATA = 65536


class ProviderHold(ValueError):
    pass


def require(ok, reason):
    if not ok:
        raise ProviderHold(reason)


def remaining(deadline):
    require(type(deadline) is int and deadline > time.monotonic_ns(),
            "R14_DEADLINE")
    return (deadline - time.monotonic_ns()) / 1e9


def _hash_file(path, expected, cap, deadline):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
    try:
        info = os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and 0 < info.st_size <= cap,
                "R14_ARTIFACT")
        h = hashlib.sha256()
        count = 0
        while True:
            remaining(deadline)
            data = os.read(fd, CHUNK)
            if not data:
                break
            count += len(data)
            require(count <= cap, "R14_ARTIFACT")
            h.update(data)
        require(count == info.st_size and h.hexdigest() == expected,
                "R14_ARTIFACT_DIGEST")
    finally:
        os.close(fd)


def _environment():
    # Runtime settings are requests, not proof of effective placement.
    # Independent device/network prevention remains mandatory.
    return {"PATH": "/usr/bin:/bin", "LANG": "C.UTF-8",
            "HOME": str(SCRATCH), "TMPDIR": str(SCRATCH),
            "OLLAMA_HOST": "127.0.0.1:11434", "OLLAMA_MODELS": str(MODELS),
            "OLLAMA_NUM_PARALLEL": "1", "OLLAMA_MAX_LOADED_MODELS": "1",
            "OLLAMA_KEEP_ALIVE": "0", "OLLAMA_CONTEXT_LENGTH": "2048",
            "OLLAMA_NOPRUNE": "true", "OLLAMA_NO_CLOUD": "1"}


def _metadata(path, deadline):
    require(path in ("/api/version", "/api/tags"), "R14_METADATA_PATH")
    conn = http.client.HTTPConnection("127.0.0.1", 11434,
                                     timeout=min(0.5, remaining(deadline)))
    try:
        conn.request("GET", path, headers={"Accept": "application/json"})
        reply = conn.getresponse()
        require(reply.status == 200 and
                (reply.getheader("Content-Type") or "").split(";", 1)[0].strip()
                == "application/json", "R14_METADATA_RESPONSE")
        data = reply.read(MAX_METADATA + 1)
        require(0 < len(data) <= MAX_METADATA
                and reply.length in (None, 0), "R14_METADATA_SIZE")
        remaining(deadline)
        return json.loads(data.decode("utf-8"))
    finally:
        conn.close()


def _check_metadata(version, tags):
    require(type(version) is dict and version.get("version") == VERSION,
            "R14_PROVIDER_VERSION")
    models = tags.get("models") if type(tags) is dict else None
    require(type(models) is list and len(models) == 1
            and type(models[0]) is dict and models[0].get("name") == MODEL
            and models[0].get("digest") in (MANIFEST_SHA, "sha256:" + MANIFEST_SHA),
            "R14_PROVIDER_MODEL")


def _check_no_listener(deadline):
    # A successful connect means a foreign listener already exists.
    # This is a refusal check, not exclusive namespace/socket proof.
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.settimeout(min(0.5, remaining(deadline)))
        try:
            sock.connect(("127.0.0.1", 11434))
        except ConnectionRefusedError:
            return
        raise ProviderHold("R14_LISTENER_EXISTS")


def _await_ready(proc, deadline):
    # Read-only readiness probes of the original local provider, never
    # retry a POST or restart a process. Refuse a contradictory response.
    while True:
        require(proc.poll() is None, "R14_PROVIDER_EXITED")
        try:
            version = _metadata("/api/version", deadline)
            break
        except ConnectionRefusedError:
            time.sleep(min(0.05, remaining(deadline)))
    _check_metadata(version, _metadata("/api/tags", deadline))
    require(proc.poll() is None, "R14_PROVIDER_EXITED")


def _check_runner():
    # The original immutable archive inventory binds the runner's bytes.
    # Check the effective executable after the actual seal and mount, not
    # just the successful API server metadata probe. No execution here.
    try:
        info = RUNNER.lstat()
        require(stat.S_ISREG(info.st_mode) and info.st_uid == 0
                and info.st_gid == os.getegid() and info.st_nlink == 1
                and stat.S_IMODE(info.st_mode) == 0o550
                and os.access(RUNNER, os.X_OK, effective_ids=True),
                "R14_RUNNER_UNAVAILABLE")
    except OSError:
        raise ProviderHold("R14_RUNNER_UNAVAILABLE") from None


def _provider_preflight(deadline):
    require(os.getuid() == os.geteuid() != 0 and os.getgid() == os.getegid() != 0
            and not os.getgroups(), "R14_NONROOT_REQUIRED")
    require(os.statvfs(RUNTIME).f_flag & os.ST_RDONLY
            and os.statvfs(MODELS).f_flag & os.ST_RDONLY
            and not (os.statvfs(SCRATCH).f_flag & os.ST_RDONLY),
            "R14_MOUNT_FLAGS")
    require(SCRATCH.is_dir() and not any(SCRATCH.iterdir()),
            "R14_SCRATCH_NOT_FRESH")
    _check_runner()
    _hash_file(BINARY, BINARY_SHA, 512 * 1024 * 1024, deadline)
    _hash_file(MANIFEST, MANIFEST_SHA, MANIFEST_LIMIT, deadline)
    _check_no_listener(deadline)


@contextmanager
def original_provider(*, deadline_ns):
    """Start exact pinned binary once inside already gated payload.

    The caller owns the original operation and independent Spirit
    isolation/admission. No API or environment flag here grants it.
    """
    _provider_preflight(deadline_ns)
    proc = subprocess.Popen([str(BINARY), "serve"], cwd=SCRATCH,
                            env=_environment(), stdin=subprocess.DEVNULL,
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            close_fds=True, shell=False)
    pidfd = None
    try:
        pidfd = os.pidfd_open(proc.pid)
        _await_ready(proc, deadline_ns)
        yield proc
    finally:
        # Original direct child cannot be PID-reused while unreaped.
        # The outer watchdog remains independently responsible for descendants.
        if proc.poll() is None:
            try:
                if pidfd is None:
                    proc.kill()
                else:
                    signal.pidfd_send_signal(pidfd, signal.SIGKILL)
            except ProcessLookupError:
                pass
        try:
            proc.wait(timeout=2)
        finally:
            if pidfd is not None:
                os.close(pidfd)


def run_public_turn(*, deadline_ns, control_fd=None, original_token=None):
    """Use Spirit's original credentialed client, never a substitute grant.

    Supervisor must independently release the gated child before calling
    this fixed payload and issue the matching one-use original admission.
    Without its exact channel this path refuses before launching Ollama.
    Returned local result remains provisional pending outer retirement.
    """
    require(type(control_fd) is int and control_fd > 2
            and type(original_token) is str, "NATIVE_ADMISSION_HOLD")
    with socket.socket(fileno=control_fd) as control:
        admission = HostedOriginalAdmission(control=control,
            original_token=original_token, owner_deadline_ns=deadline_ns)
        try:
            return _run_admitted_turn(deadline_ns=deadline_ns, admission=admission)
        finally:
            admission.close()


def _run_admitted_turn(*, deadline_ns, admission):
    with original_provider(deadline_ns=deadline_ns) as provider:
        host = RealLocalTrialHost(endpoint=ENDPOINT,
                                  owner_lifetime_deadline_ns=deadline_ns,
                                  hosted_admission=admission)
        try:
            host.stage_submission(MODEL, PROMPT)
            host.submit(PROMPT)
            frames = host.run_internal()
            reply = None
            try:
                for frame in frames:
                    require(provider.poll() is None, "R14_PROVIDER_EXITED")
                    if frame.payload["event"] == "COMMITTED":
                        require(reply is None, "R14_DUPLICATE_COMMIT")
                        reply = frame.payload.get("text")
            finally:
                frames.close()
            ref = host.local_commit_reference()
            require(type(reply) is str and bool(reply),
                    host.native_failure_code())
            require(ref is not None and host.local_outcome() == "COMMITTED_LOCAL",
                    "R14_COMMIT_EVIDENCE")
            return reply, ref
        finally:
            host.close()
