"""Disposable supervisor proof; never import from a production component."""
import fcntl
import json
import os
from pathlib import Path
import signal
import socket
import stat
import struct
import subprocess
import time


class Hold(RuntimeError):
    pass


def pid_identity(pid):
    # comm contains parentheses/spaces, starttime is overall field 22.
    return int(Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[19])


class Custody:
    def __init__(self, root, repo, env, scene):
        self.root = root.resolve(strict=True)
        if (self.root.parent != Path("/tmp") or not self.root.name.startswith("gitw-private-owner-")
                or self.root != root or repo != self.root / "local"
                or self.root.stat().st_uid != os.getuid() or stat.S_IMODE(self.root.stat().st_mode) != 0o700
                or env.get("POST_APOLLO_GIT_RETIREMENT_SMOKE") != "CI_DISPOSABLE_ONLY"
                or env.get("GITW_PRIVATE_FIXTURE_ROOT") != str(root)
                or env.get("GITW_PRIVATE_FIXTURE_SOCKET") != str(root / "private.sock")
                or env.get("XDG_DATA_HOME") != str(root / "private-data")
                or env.get("GITW_PRIVATE_FIXTURE_REPO") != str(repo)
                or scene.parent != root):
            raise Hold("OUTSIDE DISPOSABLE ROOT")
        self.repo, self.env, self.scene = repo, env, scene
        self.marker = root / "held-intent.json"
        self.lease = None
        self.child = None
        self.pidfd = None
        self.start = None
        self.socket = None

    def acquire(self):
        if self.lease is not None or self.child is not None:
            raise Hold("OWNER ALREADY SELECTED")
        fd = os.open(self.root / "sole-owner.lock", os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600)
        try:
            info = os.fstat(fd)
            if (not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_uid != os.getuid()
                    or stat.S_IMODE(info.st_mode) != 0o600):
                raise Hold("LEASE IDENTITY REFUSED")
            try:
                fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError as e:
                raise Hold("EXCLUSIVE OWNER ALREADY EXISTS") from e
            if any(path.exists() or path.is_symlink() for path in (self.marker, self.root / "held-pull.json")):
                raise Hold("UNRECONCILED WRITER INTENT // NO FALLBACK")
            self.lease = fd
        except BaseException:
            os.close(fd)
            raise

    def launch(self, log, *, child_setup=None):
        if self.lease is None or self.child is not None:
            raise Hold("NO FRESH LEASE")
        with log.open("w") as stream:
            self.child = subprocess.Popen(["qs", "-p", str(self.scene / "GitJournalPrivateWorkerNative.qml"), "--no-color"],
                env=self.env, cwd=self.scene, stdin=subprocess.DEVNULL, stdout=stream, stderr=stream,
                pass_fds=(self.lease,), start_new_session=True, preexec_fn=child_setup)
        self.pidfd = os.pidfd_open(self.child.pid)
        self.start = pid_identity(self.child.pid)

    def bind(self):
        if self.child is None or self.child.poll() is not None:
            raise Hold("CHILD NOT ALIVE")
        peer = socket.socket(socket.AF_UNIX)
        peer.settimeout(5)
        try:
            peer.connect(self.env["GITW_PRIVATE_FIXTURE_SOCKET"])
            pid, uid, _ = struct.unpack("3i", peer.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
            if pid != self.child.pid or uid != os.getuid() or pid_identity(pid) != self.start:
                raise Hold("UNTRUSTED WORKER PEER")
        except BaseException:
            peer.close()
            raise
        self.socket = peer
        return peer.makefile("rb")

    def sync_dir(self):
        fd = os.open(self.root, os.O_DIRECTORY | os.O_RDONLY | os.O_NOFOLLOW)
        try:
            os.fsync(fd)
        finally:
            os.close(fd)

    def fence(self, ticket, snapshot):
        # A crash anywhere after this point must hold, including before the
        # FileView writer can attest whether BEFORE ever reached its sidecar.
        data = {"session": self.env["GITW_PRIVATE_FIXTURE_EPOCH"], "pid": self.child.pid,
            "start": self.start, "before": ticket, "head": snapshot["head"]}
        fd = os.open(self.marker, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
        with os.fdopen(fd, "w") as stream:
            json.dump(data, stream)
            stream.flush()
            os.fsync(stream.fileno())
        self.sync_dir()

    def request(self, reader, ticket, snapshot, *, succeeded=False, metadata=None, detail=""):
        envelope = {"epoch": self.env["GITW_PRIVATE_FIXTURE_EPOCH"], "token": self.env["GITW_PRIVATE_FIXTURE_TOKEN"],
                    "ticket": ticket, "snapshot": snapshot, "succeeded": succeeded, "detail": detail,
                    "metadata": dict(metadata or {}, durableSession=True,
                                     custodySession=self.env["GITW_PRIVATE_FIXTURE_EPOCH"],
                                     custodyRequestId=ticket["requestId"])}
        self.socket.sendall((json.dumps(envelope) + "\n").encode())
        line = reader.readline(8193)
        if not line or len(line) > 8192:
            raise Hold("NO EXACT RECEIPT")
        reply = json.loads(line)
        receipt = reply.get("receipt", {})
        if (reply.get("epoch") != envelope["epoch"] or receipt.get("acknowledged") is not True
                or any(receipt.get(k) != ticket[k] for k in ("requestId", "repository", "epoch", "phase", "action"))
                or not receipt.get("operationId")
                or (ticket["phase"] != "BEFORE" and receipt["operationId"] != ticket["operationId"])):
            raise Hold("NO EXACT RECEIPT")
        return receipt

    def reconcile_held(self, base, delta, *, terminal_status=None, after_head=None):
        """Observe a clean fixture pair. Never repair or release a crash hold."""
        def load(path, maximum):
            if not path.is_relative_to(self.root):
                raise Hold("FIXTURE PATH ESCAPED")
            fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC)
            with os.fdopen(fd, "rb") as stream:
                info = os.fstat(stream.fileno())
                if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= maximum:
                    raise Hold("INVALID FIXTURE PARTITION")
                raw = stream.read(maximum + 1)
                if len(raw) != info.st_size:
                    raise Hold("PARTITION CHANGED DURING READ")
                return json.loads(raw)
        try:
            intent = load(self.marker, 8192)
            checkpoint, overlay = load(base, 64 * 1024 * 1024), load(delta, 64 * 1024 * 1024)
            generation = checkpoint["checkpointGeneration"]
            if (checkpoint["schemaVersion"] != 1 or overlay["deltaVersion"] != 1
                    or type(generation) is not int or generation < 1 or generation != overlay["baseGeneration"]
                    or intent["before"]["repository"] != str(self.repo)):
                return ("PAIR_INVALID_HELD", None)
            entries = {}
            for part in (checkpoint["entries"], overlay["records"]):
                if not isinstance(part, list) or len(part) > 500:
                    return ("PAIR_INVALID_HELD", None)
                seen = set()
                for row in part:
                    if row["id"] in seen:
                        return ("PAIR_INVALID_HELD", None)
                    seen.add(row["id"])
                    entries[row["id"]] = row
            exact = [r for r in entries.values() if r.get("metadata", {}).get("custodySession") == intent["session"]
                     and r.get("metadata", {}).get("custodyRequestId") == intent["before"]["requestId"]]
            if not exact:
                return ("NO_DURABLE_BEFORE_FOUND_HELD", None)
            if len(exact) != 1:
                return ("PAIR_INVALID_HELD", None)
            row, = exact
            if (row.get("repository") != str(self.repo) or row.get("kind") != "CONTROL/" + intent["before"]["action"].upper()
                    or row.get("before", {}).get("head") != intent["head"]):
                return ("PAIR_INVALID_HELD", None)
            if row["status"] == "RUNNING" and row["metadata"].get("durableSession") is True:
                return ("DURABLE_RUNNING_HELD", row["id"])
            if (row["status"] in ("COMPLETE", "FAILED")
                    and (terminal_status is None or row["status"] == terminal_status)
                    and row.get("after", {}).get("repository") == str(self.repo)
                    and (after_head is None or row["after"].get("head") == after_head)):
                return ("TERMINAL_FOUND_WITHOUT_RELEASE_HELD", row["id"])
        except (KeyError, OSError, TypeError, ValueError, AttributeError, Hold):
            pass
        return ("PAIR_INVALID_HELD", None)

    def clear_after_verified_terminal(self, receipt, operation_id, phase, base, delta, *, bounded=None,
                                      terminal_status=None, after_head=None):
        if (phase not in ("AFTER", "CANCEL") or receipt.get("phase") != phase
                or receipt.get("acknowledged") is not True or receipt.get("operationId") != operation_id
                or self.child.poll() is not None):
            raise Hold("TERMINAL RECEIPT OR READBACK MISSING")
        independent = bool(bounded and bounded())
        if not independent and self.reconcile_held(base, delta, terminal_status=terminal_status, after_head=after_head) \
                != ("TERMINAL_FOUND_WITHOUT_RELEASE_HELD", operation_id):
            raise Hold("TERMINAL RECEIPT OR READBACK MISSING")
        if self.child.poll() is not None:
            raise Hold("TERMINAL OWNER LOST DURING VERIFICATION")
        self.marker.unlink()
        self.sync_dir()
        return "bounded" if independent else "full"

    def hand_lock_to_child(self):
        info = os.fstat(self.lease)
        child = os.stat(f"/proc/{self.child.pid}/fd/{self.lease}")
        if (info.st_dev, info.st_ino) != (child.st_dev, child.st_ino):
            raise Hold("LEASE DID NOT REACH EXACT CHILD")
        os.close(self.lease)
        self.lease = None

    def kill_worker(self):
        if self.pidfd is not None and self.child.poll() is None:
            signal.pidfd_send_signal(self.pidfd, signal.SIGKILL)
            self.child.wait(timeout=5)

    def close(self):
        if self.socket is not None:
            self.socket.close()
        if self.child is not None and self.child.poll() is None:
            self.kill_worker()
        if self.pidfd is not None:
            os.close(self.pidfd)
        if self.lease is not None:
            os.close(self.lease)
