"""Test-only readonly preparation of one exact private managed pair."""
import hashlib
import json
import os
import select
import threading
import time

from gitw_bounded_terminal import HEADER, observe_checkpoint, regular_open, stable
from gitw_private_custody import Hold


def sidecar_identity(path, generation):
    stream, state = regular_open(path, 1024 * 1024)
    with stream:
        raw = stream.read(1024 * 1024 + 1)
        document = json.loads(raw)
        if (len(raw) != state[2] or not stable(path, stream, state)
                or document.get("deltaVersion") != 1 or document.get("baseGeneration") != generation
                or not isinstance(document.get("records"), list) or len(document["records"]) >= 48):
            raise Hold("UNVERIFIED PREPARATION SIDECAR")
    return state, hashlib.sha256(raw).digest()


def verify_pair(base, side, basis, side_basis):
    try:
        stream, state = regular_open(base, 512 * 1024 * 1024)
        with stream:
            return (state == basis.file and hashlib.file_digest(stream, "sha256").digest() == basis.digest
                    and stable(base, stream, state) and sidecar_identity(side, basis.generation) == side_basis)
    except (OSError, ValueError, TypeError, Hold):
        return False


def prepare_worker(custody, parent_fd, reader, env, request):
    choices = list((custody.root / "private-data").rglob("git-operation-journal.json"))
    if len(choices) != 1:
        raise Hold("PREPARATION CHECKPOINT MISSING")
    base, = choices
    with regular_open(base, 512 * 1024 * 1024)[0] as stream:
        header = HEADER.match(stream.read(128))
    if not header:
        raise Hold("PREPARATION CHECKPOINT NOT CANONICAL")
    generation = int(header[1])
    side = base.with_name("git-operation-journal-delta.json")
    initial_side = sidecar_identity(side, generation)
    prepare = {"repository":str(custody.repo),"selection":request["selection"],
               "nonce":request["nonce"],"generation":generation}
    epoch = env["GITW_PRIVATE_FIXTURE_EPOCH"]
    stop = threading.Event()
    result = []

    def scan():
        result.append(observe_checkpoint(base, epoch, stop.is_set))

    started = time.monotonic_ns()
    thread = threading.Thread(target=scan, daemon=True)
    thread.start()
    wait = select.poll()
    endpoints = (parent_fd, custody.pidfd, custody.socket.fileno(), 0)
    for fd in endpoints:
        wait.register(fd, select.POLLIN | select.POLLHUP)
    frame = json.dumps({"epoch":epoch,"token":env["GITW_PRIVATE_FIXTURE_TOKEN"],"prepare":prepare})
    try:
        custody.socket.sendall(frame.encode() + b"\n")
        deadline = time.monotonic() + (0.01 if env.get("GITW_PREPARATION_FAULT") == "timeout" else 40)
        actual = None
        while time.monotonic() < deadline:
            events = dict(wait.poll(min(20, max(1, int((deadline - time.monotonic()) * 1000)))))
            if any(fd in events for fd in (parent_fd, custody.pidfd, 0)):
                # In PREPARING the only acceptable further controller intent
                # is revocation; any extra data revokes instead of authorizing.
                raise Hold("PREPARATION REVOKED")
            if actual is None and custody.socket.fileno() in events:
                line = reader.readline(1537)
                if not line or len(line) > 1536:
                    raise Hold("PREPARATION OWNER REFUSED")
                actual = json.loads(line)
                if actual != {"type":"PREPARED","epoch":epoch,"prepare":prepare,"writes":False}:
                    raise Hold("PREPARATION WITNESS MISMATCH")
                wait.unregister(custody.socket.fileno())
            if actual is not None and result:
                basis, = result
                if basis is None or basis.generation != generation or not verify_pair(base, side, basis, initial_side):
                    raise Hold("PREPARATION PAIR CHANGED")
                if time.monotonic() >= deadline or wait.poll(0):
                    raise Hold("PREPARATION REVOKED OR EXPIRED DURING VERIFICATION")
                return prepare, (base, side, basis, initial_side), (time.monotonic_ns()-started)//1000
        raise Hold("PREPARATION DEADLINE")
    finally:
        stop.set()
        thread.join(timeout=.1)
