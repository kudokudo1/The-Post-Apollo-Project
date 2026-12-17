"""Test-only typed stdio broker. No repo/Git/mutation verbs and no listener."""
from concurrent.futures import ThreadPoolExecutor
import ctypes
import json
import os
from pathlib import Path
import select
import secrets
import shutil
import signal
import stat
import sys
import time

# -I excludes the script directory; include this exact generated fixture path.
sys.path.insert(0, str(Path(__file__).resolve().parent))
from gitw_private_custody import Custody, Hold, pid_identity
from gitw_bounded_terminal import observe_checkpoint, terminal_from_unchanged_checkpoint
from gitw_private_preparation import prepare_worker, verify_pair

MAX_LINE = 512
MAX_PULL = 1024 * 1024


def parent_pipe(pid, fd):
    info = os.fstat(fd)
    if not stat.S_ISFIFO(info.st_mode):
        return False
    for file in Path(f"/proc/{pid}/fd").iterdir():
        try:
            candidate = file.stat()
        except OSError:
            continue
        if (candidate.st_ino, candidate.st_dev) == (info.st_ino, info.st_dev):
            return True
    return False


def emit(message):
    data = json.dumps(message, separators=(",", ":")).encode()
    if len(data) > MAX_LINE:
        raise Hold("REPLY_LIMIT")
    os.write(1, data + b"\n")


def read_command(poll, parent, child=None, limit=MAX_LINE):
    end = time.monotonic() + 6.5
    parts = bytearray()
    while time.monotonic() < end:
        ready = dict(poll.poll(max(0, int((end - time.monotonic()) * 1000))))
        if parent in ready or (child is not None and child in ready):
            raise Hold("PROCESS_LOST")
        if not ready.get(0, 0) & select.POLLIN:
            raise Hold("NO_LIVE_CONTROLLER")
        data = os.read(0, min(8192, limit + 1 - len(parts)))
        if not data:
            raise Hold("INVALID_FRAME")
        parts.extend(data)
        if len(parts) > limit:
            raise Hold("INVALID_FRAME")
        if b"\n" in parts:
            if parts.count(b"\n") != 1 or not parts.endswith(b"\n"):
                raise Hold("INVALID_FRAME")
            try:
                return json.loads(parts)
            except (ValueError, UnicodeError):
                raise Hold("INVALID_FRAME")
    raise Hold("NO_LIVE_CONTROLLER")


def send_pull_receipts(custody, poll, parent_fd, reader, session, env):
    with ThreadPoolExecutor(max_workers=1) as executor:
        return run_pull_receipts(custody, poll, parent_fd, reader, session, env, executor)


def run_pull_receipts(custody, poll, parent_fd, reader, session, env, executor):
    future = None
    preflight_us = 0
    before_base = None
    active = ""
    finished = False
    prepared = pair = None
    offset = 0
    if env.get("GITW_FIXTURE_PREPARED_PULL") == "1":
        request = read_command(poll, parent_fd, custody.pidfd)
        if (not isinstance(request, dict) or set(request) != {"verb","sequence","session","repository","selection","nonce"}
                or request["verb"] != "PREPARE_PULL" or request["sequence"] != 2 or request["session"] != session
                or request["repository"] != str(custody.repo) or type(request["selection"]) is not int
                or not isinstance(request["nonce"], str) or not 1 <= len(request["nonce"]) <= 64):
            raise Hold("INVALID PREPARATION REQUEST")
        prepared, pair, preflight_us, selected = prepare_worker(custody, parent_fd, reader, env, request)
        emit({"type":"PREPARED","sequence":2,"session":session,"epoch":env["GITW_PRIVATE_FIXTURE_EPOCH"],
              "brokerPid":os.getpid(),"prepare":prepared,"writes":False,"prepareUs":preflight_us,"selected":selected})
        offset = 1
    for sequence in (2 + offset, 3 + offset, 4 + offset):
        step = sequence - offset
        msg = read_command(poll, parent_fd, custody.pidfd, MAX_PULL)
        if msg == {"verb": "RELEASE", "sequence": sequence, "session": session}:
            if active or not finished:
                raise Hold("PULL_STILL_HELD")
            return sequence
        if not isinstance(msg, dict) or msg.get("verb") != "PULL_JOURNAL" or msg.get("sequence") != sequence or msg.get("session") != session:
            raise Hold("INVALID_TYPED_PULL_REQUEST")
        ticket, snapshot = msg.get("ticket"), msg.get("snapshot")
        if not isinstance(ticket, dict) or not isinstance(snapshot, dict):
            raise Hold("INVALID_TYPED_PULL_REQUEST")
        phase = ticket.get("phase")
        if (finished or set(ticket) != {"requestId", "phase", "action", "repository", "epoch", "operationId"}
                or ticket["requestId"] != step - 1 or ticket["action"] != "pull"
                or ticket["repository"] != str(custody.repo) or snapshot.get("repository") != str(custody.repo)
                or (step == 2 and (phase != "BEFORE" or ticket["operationId"] != ""))
                or (step == 3 and (phase not in ("AFTER", "CANCEL") or ticket["operationId"] != active))
                or step == 4):
            raise Hold("INVALID_TYPED_PULL_REQUEST")
        if step == 2:
            if prepared:
                if (ticket["epoch"] != prepared["selection"] or msg.get("preparedNonce") != prepared["nonce"]
                        or (prepared["projected"] and len(json.dumps(snapshot).encode()) > 256 * 1024)
                        or not verify_pair(*pair)):
                    raise Hold("PREPARATION STALE BEFORE DURABLE BEGIN")
                msg["metadata"] = dict(msg.get("metadata") or {}, preparedNonce=prepared["nonce"])
            custody.marker = custody.root / "held-pull.json"
            custody.fence(ticket, snapshot)
            if prepared and env.get("GITW_PRIVATE_BROKER_PULL_FAULT") == "write-after-prep":
                # Deliberate disposable post-witness FileView failure.
                pair[1].unlink()
                pair[1].mkdir()
            if not prepared and env.get("GITW_PRIVATE_BROKER_VERIFY") == "bounded":
                candidates = list((custody.root / "private-data").rglob("git-operation-journal.json"))
                if len(candidates) == 1:
                    before_base, = candidates
                    def collect():
                        initial = time.monotonic_ns()
                        witness = observe_checkpoint(before_base, env["GITW_PRIVATE_FIXTURE_EPOCH"])
                        return witness, (time.monotonic_ns() - initial) // 1000
                    future = executor.submit(collect)
            selected_epoch = ticket["epoch"]
        elif ticket["epoch"] != selected_epoch:
            raise Hold("STALE_PULL_SELECTION")
        write_started = time.monotonic_ns()
        receipt = custody.request(reader, ticket, snapshot, succeeded=msg.get("succeeded") is True,
                                  metadata=msg.get("metadata"), detail=msg.get("detail", ""))
        owner_us = (time.monotonic_ns() - write_started) // 1000
        verify_us = 0
        verification = "none"
        if step == 2:
            active = receipt["operationId"]
            if env.get("GITW_PRIVATE_BROKER_PULL_FAULT") == "lost-before":
                custody.kill_worker()
                raise Hold("WRITER_LOST_BEFORE_RELAY")
        else:
            verify_started = time.monotonic_ns()
            matches = list((custody.root / "private-data").rglob("git-operation-journal.json"))
            if len(matches) != 1:
                raise Hold("NO_EXACT_FIXTURE_CHECKPOINT")
            base, = matches
            delta = base.with_name("git-operation-journal-delta.json")
            bounded = None
            if (prepared and base == pair[0]) or (future is not None and base == before_base):
                if prepared:
                    witness = pair[2]
                else:
                    witness, preflight_us = future.result(timeout=3)
                intent = json.loads(custody.marker.read_bytes())
                bounded = lambda: terminal_from_unchanged_checkpoint(base, delta, witness,
                    intent, active, phase, msg.get("succeeded") is True, snapshot.get("head"))
            verification = custody.clear_after_verified_terminal(receipt, active, phase, base, delta,
                bounded=bounded, terminal_status="COMPLETE" if phase == "AFTER" and msg.get("succeeded") is True else "FAILED",
                after_head=snapshot.get("head"))
            verify_us = (time.monotonic_ns() - verify_started) // 1000
            custody.marker = custody.root / "held-intent.json"
            active = ""
            finished = True
        compact = {key: receipt[key] for key in ("requestId", "phase", "action", "repository",
            "epoch", "operationId", "acknowledged", "error")}
        # Receipt-only transport; do not forward snapshots, raw history, or
        # caller text. The bound is distinct from the input snapshot bound.
        reply = {"type":"RECEIPT", "sequence":sequence, "session":session,
            "epoch":env["GITW_PRIVATE_FIXTURE_EPOCH"], "brokerPid":os.getpid(), "receipt":compact,
            "ownerUs":owner_us, "verifyUs":verify_us, "preflightUs":preflight_us, "verification":verification}
        raw = json.dumps(reply, separators=(",", ":")).encode()
        if len(raw) > 4096:
            raise Hold("PULL_RECEIPT_LIMIT")
        os.write(1, raw + b"\n")
    raise Hold("MISSING_RELEASE")


def run():
    start_ns = time.monotonic_ns()
    env = os.environ.copy()
    root = Path(env["GITW_PRIVATE_FIXTURE_ROOT"])
    scene = Path(__file__).resolve().parent
    requester = os.getppid()
    qs = Path(shutil.which("qs") or "").resolve(strict=True)
    if (os.stat(f"/proc/{requester}").st_uid != os.getuid()
            or Path(f"/proc/{requester}/exe").resolve(strict=True) != qs
            or not parent_pipe(requester, 0) or not parent_pipe(requester, 1)):
        raise Hold("UNVERIFIED_QT_PARENT")
    requester_start = pid_identity(requester)
    parent_fd = os.pidfd_open(requester)
    poll = select.poll()
    poll.register(parent_fd, select.POLLIN)
    poll.register(0, select.POLLIN | select.POLLHUP)
    client_session = env["GITW_PRIVATE_BROKER_SESSION"]
    if len(client_session) != 48 or any(ch not in "0123456789abcdef" for ch in client_session):
        raise Hold("INVALID_CONTROLLER_SESSION")
    want = {"verb": "ADMIT", "sequence": 1, "session": client_session}
    if read_command(poll, parent_fd) != want or pid_identity(requester) != requester_start:
        raise Hold("UNVERIFIED_ADMISSION")

    pull = env.get("GITW_PRIVATE_QT_BROKER_PULL") == "1"
    custody = Custody(root, root / "local", dict(env, XDG_DATA_HOME=str(root / "private-data"), GITW_PRIVATE_FIXTURE_BROKER_ONLY="1",
        GITW_PRIVATE_FIXTURE_BROKER_PULL="1" if pull else "0"), scene)
    custody.acquire()
    broker_pid = os.getpid()
    prctl = ctypes.CDLL(None, use_errno=True).prctl

    def worker_guard():
        # Only this single-threaded disposable broker spawns the worker.
        if prctl(1, signal.SIGKILL, 0, 0, 0) != 0 or os.getppid() != broker_pid:
            os._exit(93)

    try:
        custody.launch(root / "broker-owned-worker.log", child_setup=worker_guard)
        poll.register(custody.pidfd, select.POLLIN)
        worker_start = custody.start
        deadline = time.monotonic() + 5
        while not Path(env["GITW_PRIVATE_FIXTURE_SOCKET"]).is_socket():
            if time.monotonic() >= deadline or custody.child.poll() is not None or os.getppid() != requester:
                raise Hold("WORKER_UNAVAILABLE")
            time.sleep(.01)
        # This binds Linux peer PID/start to the exact spawned process.
        # No caller-provided token, PID, command or file path is forwarded.
        child_reply = custody.bind()
        if child_reply:
            challenge = secrets.token_hex(24)
            data = json.dumps({"actor": challenge, "epoch": env["GITW_PRIVATE_FIXTURE_EPOCH"],
                               "token": env["GITW_PRIVATE_FIXTURE_TOKEN"]}, separators=(",", ":"))
            custody.socket.sendall(data.encode() + b"\n")
            reply = child_reply.readline(MAX_LINE + 1)
            if not reply or len(reply) > MAX_LINE or json.loads(reply) != {
                "type": "ACTOR", "challenge": challenge, "epoch": env["GITW_PRIVATE_FIXTURE_EPOCH"], "write": False
            }:
                raise Hold("WORKER_CHALLENGE_REFUSED")
        custody.hand_lock_to_child()
        # This is a fixture admission marker only, not a fake Git receipt.
        # Keeping it after a lost peer makes replacement refuse explicitly.
        hold_fd = os.open(custody.marker, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
        with os.fdopen(hold_fd, "w") as hold:
            json.dump({"schema": "fixture-admission-only", "epoch": env["GITW_PRIVATE_FIXTURE_EPOCH"],
                       "broker": broker_pid, "worker": custody.child.pid}, hold)
            hold.flush()
            os.fsync(hold.fileno())
        custody.sync_dir()
        if custody.child.poll() is not None or os.getppid() != requester:
            raise Hold("PROCESS_LOST")
        emit({"type": "ADMITTED", "sequence": 1, "session": client_session,
              "epoch": env["GITW_PRIVATE_FIXTURE_EPOCH"], "brokerPid": broker_pid,
              "requesterPid": requester, "workerPid": custody.child.pid, "workerStart": worker_start,
              "lease": "CHILD_HELD", "write": False, "startupUs": (time.monotonic_ns() - start_ns) // 1000})
        if pull:
            release_sequence = send_pull_receipts(custody, poll, parent_fd, child_reply, client_session, env)
        else:
            release_sequence = 2
            if read_command(poll, parent_fd, custody.pidfd) != {"verb": "RELEASE", "sequence": 2, "session": client_session}:
                raise Hold("UNVERIFIED_RELEASE")
        child_reply.close()
        custody.kill_worker()
        # The child is already dead before removing the admission fence;
        # checked replacements are blocked by that fence until this step.
        # Existing acquire() rejects fenced paths; the marker still fully holds.
        custody.marker.unlink()
        custody.sync_dir()
        emit({"type": "RELEASED", "sequence": release_sequence, "session": client_session,
              "epoch": env["GITW_PRIVATE_FIXTURE_EPOCH"], "brokerPid": broker_pid,
              "write": False})
    finally:
        custody.close()
        os.close(parent_fd)


if __name__ == "__main__":
    try:
        run()
    except (Hold, OSError, KeyError, ValueError, RuntimeError):
        # One fixed non-authorizing line; never expose paths, secrets, or
        # exception content to a renderer or an unproven caller.
        try:
            emit({"type": "HELD", "write": False})
        except OSError:
            pass
        sys.exit(65)
