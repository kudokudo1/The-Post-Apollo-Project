"""R17: original supervisor-side First Light admission exchange.

Transport only, not a policy issuer. No CLI, dispatch or native execution.
The trusted supervisor must establish original operator authority and complete
isolation before ARM. A POST receipt is not permission; the final grant path
remains held until independent current-provider/recipient checks are integrated.
"""
from contextlib import contextmanager
import os
import stat
from pathlib import Path
import select
import socket
import sys
import time

from h14d_runtime_gate_r13 import GatedOriginal, _kernel_abstract
from h14d_gated_isolation import _admission_identity
from first_light_hosted_r15 import require, _id, _token
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
from first_light_trial_host import (
    _HOSTED_FRAME, _HOSTED_ARM, _HOSTED_POST, _HOSTED_GRANT, _hosted_receive,
    MODEL, PROMPT, ENDPOINT, NUM_CTX, MAX_PREDICT, prepare_chat_request,
)

_ZERO = bytes(16)


class OriginalAdmissionExchange:
    """One original parent endpoint and exact fixed B2 request commitment.

    No caller-provided digest, model, prompt, deadline, operation, or grant.
    The socket remains owned by GatedOriginal, including failure retirement.
    """
    def __init__(self, original, *, token, uid, gid):
        require(type(original) is GatedOriginal and os.geteuid() == 0,
                "R17_SUPERVISOR")
        original._owner()
        require(original.phase == "SETUP_COMPLETE" and original.status is None,
                "R17_ORIGINAL_PHASE")
        _admission_identity(original)
        self.original = original
        self.token = bytes.fromhex(_token(token))
        self.uid, self.gid = _id(uid), _id(gid)
        self.deadline_ns = original.stop_ns
        self.digest = bytes.fromhex(prepare_chat_request(
            model=MODEL, messages=[{"role": "user", "content": PROMPT}],
            endpoint=ENDPOINT, num_ctx=NUM_CTX, max_predict=MAX_PREDICT
        ).body_sha256)
        self._state = "FRESH"
        self._post = None

    @contextmanager
    def _channel(self):
        self.original._owner()
        child = self.original
        fd = child.admission_control
        require(type(fd) is int and fd > 2 and not os.get_inheritable(fd),
                "R17_CHANNEL_LOST")
        st = os.fstat(fd)
        require(stat.S_ISSOCK(st.st_mode)
                and (st.st_dev, st.st_ino) == child.admission_parent_identity,
                "R17_CHANNEL_LOST")
        sock = socket.socket(fileno=fd)
        try:
            # Sending may autobind the two original endpoints. Names are
            # not identity: require retained inode and per-message sender.
            require(sock.family == socket.AF_UNIX
                    and sock.getsockopt(socket.SOL_SOCKET, socket.SO_TYPE) == socket.SOCK_SEQPACKET
                    and sock.getsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED) == 1
                    and all(name == "" or _kernel_abstract(name)
                            for name in (sock.getsockname(), sock.getpeername())),
                    "R17_CHANNEL_LOST")
            yield sock
        finally:
            # GatedOriginal owns close. Never close or duplicate its FD.
            sock.detach()

    def _live(self, phase):
        child = self.original
        child._owner()
        require(os.geteuid() == 0 and child.phase == phase
                and child.status is None and child.pidfd is not None
                and time.monotonic_ns() < self.deadline_ns
                and not select.select([child.pidfd], [], [], 0)[0],
                "R17_ORIGINAL_LOST")
        child._require_watchdog()

    def queue_arm(self):
        """Queue exact ARM after caller's independent pre-release checks.

        This is the transport step only. No integrated caller exists yet;
        do not call on an unqualified native run.
        """
        require(self._state == "FRESH", "R17_ORIGINAL_SPENT")
        self._state = "SPENT"
        self._live("SETUP_COMPLETE")
        self.original._check_placement()
        require(time.monotonic_ns() < self.original.prefix_ns, "R17_PREFIX")
        frame = _HOSTED_FRAME.pack(_HOSTED_ARM, self.token, self.digest,
                                   self.deadline_ns, _ZERO, _ZERO)
        with self._channel() as sock:
            # A single short packet, no blocking beyond the prefix.
            sock.settimeout(max(0, (self.original.prefix_ns -
                                    time.monotonic_ns()) / 1e9))
            require(sock.send(frame) == len(frame)
                    and time.monotonic_ns() < self.original.prefix_ns,
                    "R17_ARM_SEND")
        self._state = "ARMED"

    def receive_post_if_ready(self):
        """Consume the one exact child request without stalling monitoring.

        Call after the original resource sample. A missing packet returns
        False; a bad packet permanently spends the exchange. No grant sent.
        """
        require(self._state == "ARMED", "R17_ORIGINAL_SPENT")
        # Loss or receive failure spends this original, including EOF.
        self._state = "SPENT"
        self._live("RELEASE_SPENT")
        with self._channel() as sock:
            if not select.select([sock], [], [], 0)[0]:
                self._state = "ARMED"
                return False
            # Only the original direct child, not its provider or a sibling.
            data = _hosted_receive(sock, min(self.deadline_ns,
                time.monotonic_ns() + 50_000_000),
                (self.original.pid, self.uid, self.gid))
        marker, token, digest, deadline, operation, attempt = _HOSTED_FRAME.unpack(data)
        require((marker, token, digest, deadline) ==
                (_HOSTED_POST, self.token, self.digest, self.deadline_ns)
                and operation != _ZERO and attempt != _ZERO,
                "R17_POST_BINDING")
        self._live("RELEASE_SPENT")
        self._post = (operation, attempt)
        self._state = "POST_RECEIVED"
        return True

    def held_grant_frame(self):
        """Exact response bytes for later independent decision; no send API."""
        require(self._state == "POST_RECEIVED" and self._post is not None,
                "R17_POST_UNAVAILABLE")
        return _HOSTED_FRAME.pack(_HOSTED_GRANT, self.token, self.digest,
                                  self.deadline_ns, *self._post)
