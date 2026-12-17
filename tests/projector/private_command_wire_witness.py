"""Disposable Projector command wire witness; never imported by the shell.

One fresh anonymous socket, actual per-message Linux peer credentials, and a
pidfd for one spawned fixture process. No compositor/client/device access.
The actor is a small instrumented stand-in, not a packaged Qt/Projector actor.
"""
import json
import os
import select
import socket
import struct
import subprocess
import sys

LIMIT = 8192
CREDENTIALS = struct.Struct("3i")
OPS = frozenset(("status", "toggle", "openKnowledgeReference"))
FD_OPTS = socket.AF_UNIX, socket.SOCK_SEQPACKET


def send(s, message):
    wire = json.dumps(message, ensure_ascii=True, separators=(",", ":")).encode()
    if len(wire) > LIMIT or s.send(wire) != len(wire):
        raise ValueError("invalid frame size")


def receive(s, expected_pid, pidfd):
    if select.select([pidfd], [], [], 0)[0]:
        raise ValueError("peer retired")
    packet, metadata, flags, _ = s.recvmsg(LIMIT, socket.CMSG_SPACE(CREDENTIALS.size))
    if not packet or flags & (socket.MSG_TRUNC | socket.MSG_CTRUNC):
        raise ValueError("missing or truncated frame")
    creds = [CREDENTIALS.unpack(raw) for level, kind, raw in metadata
             if (level, kind) == (socket.SOL_SOCKET, socket.SCM_CREDENTIALS)
             and len(raw) == CREDENTIALS.size]
    if creds != [(expected_pid, os.getuid(), os.getgid())]:
        raise ValueError("unexpected peer")
    if select.select([pidfd], [], [], 0)[0]:
        raise ValueError("peer retired")
    value = json.loads(packet)
    if not isinstance(value, dict):
        raise ValueError("expected object")
    return value


def actor(s, parent, epoch):
    parent_lifetime = os.pidfd_open(parent)
    opened = False
    sequence = 0
    try:
        send(s, {"ready": epoch})
        while True:
            ready = select.select([s, parent_lifetime], [], [], 5)[0]
            if s not in ready or parent_lifetime in ready:
                return
            request = receive(s, parent, parent_lifetime)
            op = request.get("op")
            expected = {"epoch", "seq", "op"} | (
                {"value"} if op == "openKnowledgeReference" else set())
            if (set(request) != expected or request["epoch"] != epoch or
                    type(request["seq"]) is not int or request["seq"] != sequence + 1 or not isinstance(op, str)
                    or op not in OPS):
                raise ValueError("invalid command")
            sequence += 1
            accepted = True
            if op == "toggle":
                opened = not opened
            elif op == "openKnowledgeReference":
                # Fixture-only acknowledgment. Production reference decoding
                # and opening remains ProjectorW's job, not the transport's.
                accepted = request["value"] == "projector-fixture-reference"
                if accepted:
                    opened = True
            send(s, dict(epoch=epoch, seq=sequence, opened=opened, accepted=accepted))
    finally:
        os.close(parent_lifetime)


def fork_wrong_peer(s, message):
    pid = os.fork()
    if pid == 0:
        try:
            send(s, message)
            os._exit(0)
        except BaseException:
            os._exit(1)
    _, status = os.waitpid(pid, 0)
    assert status == 0


def qualify(attack):
    epoch = os.urandom(16).hex()
    parent, child = socket.socketpair(*FD_OPTS)
    with parent, child:
        for endpoint in parent, child:
            endpoint.settimeout(3)
            endpoint.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
        # Fixed interpreter and exact same test file, no shell, no external
        # argv/env/config supplied by any peer, no path to join as other apps.
        with subprocess.Popen(
            [sys.executable, "-I", os.path.abspath(__file__), "actor",
             str(child.fileno()), str(os.getpid()), epoch],
            close_fds=True, pass_fds=(child.fileno(),),
            env={"PATH": "/usr/bin:/bin"}, stdin=subprocess.DEVNULL,
        ) as process:
            pidfd = os.pidfd_open(process.pid)
            try:
                assert receive(parent, process.pid, pidfd) == {"ready": epoch}
                if attack == "sibling":
                    fork_wrong_peer(parent, dict(epoch=epoch, seq=1, op="toggle"))
                child.close()  # now only designated actor holds other end
                if attack == "sibling":
                    assert process.wait(timeout=3) == 19
                    return
                for i, (op, params, open_state, accepted) in enumerate([
                    ("status", {}, False, True), ("toggle", {}, True, True),
                    ("toggle", {}, False, True),
                    ("openKnowledgeReference", {"value": "invalid"}, False, False),
                    ("openKnowledgeReference", {"value": "projector-fixture-reference"}, True, True),
                    ("status", {}, True, True),
                ], 1):
                    send(parent, dict(epoch=epoch, seq=i, op=op, **params))
                    assert receive(parent, process.pid, pidfd) == dict(
                        epoch=epoch, seq=i, opened=open_state, accepted=accepted)
                forged = {"epoch": epoch, "seq": 7, "op": "status"}
                if attack == "old_epoch":
                    forged["epoch"] = "retired"
                elif attack == "replay":
                    forged["seq"] = 6
                else:
                    forged["op"] = "geometry"
                send(parent, forged)
                assert process.wait(timeout=3) == 19
                try:
                    receive(parent, process.pid, pidfd)
                except ValueError as err:
                    assert str(err) == "peer retired"
                else:
                    raise AssertionError("retired actor accepted")
            finally:
                os.close(pidfd)
                if process.poll() is None:
                    process.terminate()


if __name__ == "__main__":
    if len(sys.argv) == 5 and sys.argv[1] == "actor":
        with socket.socket(fileno=int(sys.argv[2])) as fd:
            try:
                actor(fd, int(sys.argv[3]), sys.argv[4])
            except (ValueError, OSError):
                sys.exit(19)
    else:
        for case in ("sibling", "old_epoch", "replay", "unlisted_op"):
            qualify(case)
        print("PROJECTOR_PRIVATE_COMMAND_WIRE_PASS")
