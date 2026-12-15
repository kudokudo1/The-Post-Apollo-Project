"""R17: original supervisor-side First Light admission exchange.

The trusted supervisor must establish original operator authority and
complete isolation before ARM. Final grant is one-use and conditional on
the retained R24 disposition, independent Spirit checks, live provider
and resource evidence. No standalone invocation or authority.
"""
from contextlib import ExitStack, contextmanager
from dataclasses import dataclass, field
import re
import os
import stat
from pathlib import Path
import select
import socket
import sys
import time

from h14d_runtime_gate_r13 import GatedOriginal, _kernel_abstract, _membership
from h14d_gated_isolation import _admission_identity, _fields, _read_at
from h14d_resource_witness import _read
from first_light_provider_r14 import BINARY
from first_light_hosted_r15 import require, _id, _token
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
from first_light_trial_host import (
    _HOSTED_FRAME, _HOSTED_ARM, _HOSTED_POST, _HOSTED_GRANT, _hosted_receive,
    MODEL, PROMPT, ENDPOINT, NUM_CTX, MAX_PREDICT, prepare_chat_request,
    CHERRY_DESKTOP_PROFILE, _LOCAL_ARM, _LOCAL_POST, _LOCAL_GRANT,
)

_ZERO = bytes(16)


class OriginalAdmissionExchange:
    """One original parent endpoint and exact fixed B2 request commitment.

    No caller-provided digest, model, prompt, deadline, operation, or grant.
    The socket remains owned by GatedOriginal, including failure retirement.
    """
    _arm_marker, _post_marker, _grant_marker = _HOSTED_ARM, _HOSTED_POST, _HOSTED_GRANT
    _model, _context, _predict = MODEL, NUM_CTX, MAX_PREDICT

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
            model=self._model, messages=[{"role": "user", "content": PROMPT}],
            endpoint=ENDPOINT, num_ctx=self._context, max_predict=self._predict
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
        frame = _HOSTED_FRAME.pack(self._arm_marker, self.token, self.digest,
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
                (self._post_marker, self.token, self.digest, self.deadline_ns)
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
        return _HOSTED_FRAME.pack(self._grant_marker, self.token, self.digest,
                                  self.deadline_ns, *self._post)

class LocalOriginalAdmissionExchange(OriginalAdmissionExchange):
    """Local fixed-public transport only; no local grant policy yet.

    HostedAdmissionMonitor rejects this distinct exact type. A local policy
    must independently authorize and observe the original before any grant.
    """
    _arm_marker, _post_marker, _grant_marker = _LOCAL_ARM, _LOCAL_POST, _LOCAL_GRANT
    _model = CHERRY_DESKTOP_PROFILE.model
    _context = CHERRY_DESKTOP_PROFILE.num_ctx
    _predict = CHERRY_DESKTOP_PROFILE.max_predict


# The qualified Linux x86-64 runtime has exactly one fixed IPv4 listener.
_LOOPBACK = b"0100007F"
_LISTENER = _LOOPBACK + b":2CAA"
_DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC


def _pid_set(raw):
    fields = raw.split()
    require(all(re.fullmatch(rb"[1-9][0-9]{0,9}", v) for v in fields)
            and len(set(fields)) == len(fields), "R17_PROCESS_INVENTORY")
    return {int(v) for v in fields}


def _tcp_rows(raw, *, ipv6=False):
    lines = raw.splitlines()
    require(bool(lines) and b"local_address" in lines[0]
            and b"inode" in lines[0], "R17_TCP_INVENTORY")
    endpoint = rb"[0-9A-F]{32}:[0-9A-F]{4}" if ipv6 else rb"[0-9A-F]{8}:[0-9A-F]{4}"
    result = []
    for line in lines[1:]:
        row = line.split()
        require(len(row) >= 10
                and re.fullmatch(endpoint, row[1])
                and re.fullmatch(endpoint, row[2])
                and re.fullmatch(rb"[0-9A-F]{2}", row[3])
                and re.fullmatch(rb"[0-9]{1,20}", row[9]),
                "R17_TCP_INVENTORY")
        result.append((row[1], row[2], row[3], int(row[9])))
    return result


def _socket_inodes(proc):
    fd = os.open("fd", _DIR, dir_fd=proc)
    try:
        names = os.listdir(fd)
        require(len(names) <= 512 and
                all(re.fullmatch(r"[0-9]{1,10}", n) for n in names),
                "R17_PROVIDER_FDS")
        result = set()
        for name in names:
            try:
                link = os.readlink(name, dir_fd=fd)
            except FileNotFoundError:
                # A closed FD cannot establish socket ownership. The
                # relevant listener/client identities must survive both reads.
                continue
            found = re.fullmatch(r"socket:\[([1-9][0-9]{0,19})\]", link)
            if found:
                result.add(int(found.group(1)))
        return result
    finally:
        os.close(fd)


def _listener_and_client(tcp, tcp6, *, provider_fds, client_fds):
    rows = _tcp_rows(tcp)
    other = _tcp_rows(tcp6, ipv6=True)
    listeners = [row for row in rows if row[2] == b"0A"]
    require(len(listeners) == 1 and not any(row[2] == b"0A" for row in other),
            "R17_LISTENER_INVENTORY")
    local, remote, state, listener = listeners[0]
    require(local == _LISTENER and remote == b"00000000:0000"
            and listener > 0 and listener in provider_fds
            and listener not in client_fds, "R17_LISTENER_IDENTITY")
    connections = [row for row in rows if row[2] == b"01"
                   and row[1].startswith(_LOOPBACK + b":")
                   and row[3] in client_fds]
    require(len(connections) == 1, "R17_CLIENT_CONNECTION")
    client, destination, _, client_inode = connections[0]
    require(destination == _LISTENER and client != _LISTENER
            and client_inode > 0 and client_inode not in provider_fds,
            "R17_CLIENT_DESTINATION")
    reciprocal = [row for row in rows if row[:3] == (_LISTENER, client, b"01")]
    # Linux may report inode 0 while the established connection is queued
    # for accept. If accepted, the actual endpoint must be the same provider.
    require(len(reciprocal) == 1 and
            (reciprocal[0][3] == 0 or reciprocal[0][3] in provider_fds),
            "R17_PROVIDER_CONNECTION")
    return listener, client_inode


def _provider_status(raw, *, parent, uid, gid):
    caps = (b"CapInh", b"CapPrm", b"CapEff", b"CapBnd", b"CapAmb")
    f = _fields(raw, (b"PPid", b"Uid", b"Gid", b"Groups",
                      b"NoNewPrivs", b"Seccomp", b"TracerPid", *caps))
    require(f[b"PPid"] == str(parent).encode()
            and f[b"Uid"].split() == [str(uid).encode()] * 4
            and f[b"Gid"].split() == [str(gid).encode()] * 4
            and not f[b"Groups"]
            and f[b"NoNewPrivs"] == b"1" and f[b"Seccomp"] == b"2"
            and f[b"TracerPid"] == b"0"
            and all(f[k] == b"0000000000000000" for k in caps),
            "R17_PROVIDER_CREDENTIALS")


def _identity(st):
    return st.st_dev, st.st_ino


@dataclass(frozen=True, slots=True)
class ProviderObservation:
    pid: int
    executable: tuple
    listener_inode: int
    client_inode: int
    observed_ns: int
    _verify: object = field(repr=False, compare=False)

    def recheck(self):
        require(self._verify() == (self.listener_inode, self.client_inode),
                "R17_PROVIDER_CHANGED")


@contextmanager
def retain_post_provider(exchange, *, runtime_fd):
    """Pin/read the actual original provider at the received pre-POST boundary.

    Discover the sole direct provider from kernel custody, not a child-supplied
    PID or HTTP metadata. Bind its executable to the original sealed R12
    runtime, its scope and network namespace to the original client, and its
    listener to that client's actual connected socket. Read-only observation,
    not a permission token. No grant or provider launch is performed here.
    """
    require(type(exchange) in (OriginalAdmissionExchange, LocalOriginalAdmissionExchange)
            and exchange._state == "POST_RECEIVED", "R17_POST_UNAVAILABLE")
    exchange._live("RELEASE_SPENT")
    original = exchange.original
    inner = original.inner
    require(inner is not None and type(runtime_fd) is int and runtime_fd > 2,
            "R17_PROVIDER_SCOPE")
    with ExitStack() as stack:
        def keep(path, flags, *, dir_fd=None):
            fd = os.open(path, flags, dir_fd=dir_fd)
            stack.callback(os.close, fd)
            return fd

        client = keep("/proc/%d" % original.pid, _DIR)
        task = "task/%d/children" % original.pid
        children = _pid_set(_read_at(client, task))
        require(len(children) == 1, "R17_PROVIDER_CHILD")
        provider_pid, = children
        provider = keep("/proc/%d" % provider_pid, _DIR)
        pidfd = os.pidfd_open(provider_pid)
        stack.callback(os.close, pidfd)
        bin_dir = keep("bin", _DIR, dir_fd=runtime_fd)
        executable = keep("ollama", os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC,
                          dir_fd=bin_dir)
        binary = os.fstat(executable)
        require(stat.S_ISREG(binary.st_mode) and binary.st_uid == 0
                and not binary.st_mode & 0o222, "R17_PROVIDER_EXECUTABLE")
        network = keep("net", _DIR, dir_fd=client)
        expected = _identity(binary)

        def verify():
            exchange._live("RELEASE_SPENT")
            inner._check()
            require(not select.select([pidfd], [], [], 0)[0]
                    and _identity(os.stat("/proc/%d" % provider_pid))
                        == _identity(os.fstat(provider))
                    and _identity(os.stat("/proc/%d" % original.pid))
                        == _identity(os.fstat(client)),
                    "R17_PROVIDER_LOST")
            require(_pid_set(_read_at(client, task)) == {provider_pid}
                    and _pid_set(_read(inner.fds[-1], "cgroup.procs"))
                        == {original.pid, provider_pid},
                    "R17_PROVIDER_SCOPE")
            for pid in (original.pid, provider_pid):
                _membership(pid, inner.parts)
            _provider_status(_read_at(provider, "status"), parent=original.pid,
                             uid=exchange.uid, gid=exchange.gid)
            require(_identity(os.stat("exe", dir_fd=provider)) == expected
                    and _read_at(provider, "cmdline") ==
                        os.fsencode(BINARY) + b"\0serve\0",
                    "R17_PROVIDER_EXECUTABLE")
            for namespace in ("ns/net", "ns/mnt"):
                require(_identity(os.stat(namespace, dir_fd=client)) ==
                        _identity(os.stat(namespace, dir_fd=provider)),
                        "R17_PROVIDER_NAMESPACE")
            pair = _listener_and_client(_read_at(network, "tcp"),
                _read_at(network, "tcp6"), provider_fds=_socket_inodes(provider),
                client_fds=_socket_inodes(client))
            exchange._live("RELEASE_SPENT")
            require(not select.select([pidfd], [], [], 0)[0], "R17_PROVIDER_LOST")
            return pair

        first = verify()
        require(verify() == first, "R17_PROVIDER_CHANGED")
        # Hold original process/executable handles through caller's future
        # decision. This callback-free seam does not issue any authorization.
        yield ProviderObservation(provider_pid, expected, *first, time.monotonic_ns(), verify)
        # After the grant, provider may accept POST, spawn runner or retire.
        # Requiring pre-POST topology after effect would be a false refusal.
        if exchange._state != "GRANTED":
            require(verify() == first, "R17_PROVIDER_CHANGED")


class HostedAdmissionMonitor:
    """Fixed integration with R13's retained resource-monitoring loop.

    No general callback or caller-provided permission. At this checkpoint
    the provider observation and original request are joined after a valid
    live Heart sample; the missing actual-run authority still fails closed.
    A future grant must occur inside the retained provider context, never
    from a cached observation or after the supervisor's original deadline.
    """
    _exchange_type = OriginalAdmissionExchange

    def __init__(self, exchange, trial, *, runtime_fd, grant_policy=None):
        require(type(exchange) is self._exchange_type
                and exchange._state == "ARMED"
                and exchange.original.inner is trial.inner
                and type(runtime_fd) is int and runtime_fd > 2,
                "R18_MONITOR_ADMISSION")
        trial.inner._check()
        trial.outer._check()
        st = os.fstat(runtime_fd)
        require(stat.S_ISDIR(st.st_mode), "R18_RUNTIME_HANDLE")
        self.exchange, self.trial = exchange, trial
        self.runtime_fd = runtime_fd
        self.runtime_identity = _identity(st)
        self.last_sample_ns = None
        if grant_policy is not None:
            from first_light_authority_r24 import HostedGrantPolicy
            policy_type = HostedGrantPolicy
            if type(self) is LocalAdmissionMonitor:
                from first_light_supervisor_r20 import LocalGrantPolicy
                policy_type = LocalGrantPolicy
            require(type(grant_policy) is policy_type
                    and grant_policy.original is exchange.original
                    and grant_policy.runtime_fd == runtime_fd
                    and grant_policy.inp.uid == exchange.uid
                    and grant_policy.inp.gid == exchange.gid
                    and grant_policy.inp.token == exchange.token.hex()
                    and grant_policy.disposition["request_sha256"] == exchange.digest.hex(),
                    "R24_GRANT_POLICY")
        self.grant_policy = grant_policy

    def observe_after_sample(self, sample):
        original = self.exchange.original
        original._owner()
        self.exchange._live("RELEASE_SPENT")
        require(original.inner is self.trial.inner
                and _identity(os.fstat(self.runtime_fd)) == self.runtime_identity
                and original.launch_ns <= sample.start_ns <= sample.end_ns
                <= time.monotonic_ns() < original.stop_ns
                and (self.last_sample_ns is None or
                     self.last_sample_ns <= sample.start_ns)
                and sample.populated == 1 and sample.levels[-1].tasks > 0,
                "R18_MONITOR_SAMPLE")
        self.last_sample_ns = sample.end_ns
        if self.grant_policy is not None:
            self.grant_policy.check_live()
        if self.exchange._state == "GRANTED":
            return
        if not self.exchange.receive_post_if_ready():
            return
        from first_light_diagnostics_r25 import emit
        emit("PROVIDER_POST_RECEIVED")
        with retain_post_provider(self.exchange, runtime_fd=self.runtime_fd) as provider:
            emit("PROVIDER_WITNESSED")
            require(self.grant_policy is not None, "R18_FINAL_AUTHORITY_HOLD")
            self._grant_original(provider, sample)

    def _grant_original(self, provider, sample):
        from h14d_resource_witness import MAX_GAP_NS
        exchange = self.exchange
        require(type(provider) is ProviderObservation and exchange._state == "POST_RECEIVED",
                "R24_PROVIDER_WITNESS")
        self.grant_policy.verify_before_post()
        from first_light_diagnostics_r25 import emit
        emit("POST_ISOLATION_VERIFIED")
        provider.recheck()
        exchange._live("RELEASE_SPENT")
        self.grant_policy.check_live()
        require(0 <= time.monotonic_ns() - sample.end_ns <= MAX_GAP_NS,
                "R24_GRANT_SAMPLE_STALE")
        frame = exchange.held_grant_frame()
        # Spend before transmission: loss/partial/refusal cannot be retried.
        exchange._state = "SPENT"
        with exchange._channel() as sock:
            left = (exchange.deadline_ns - time.monotonic_ns()) / 1e9
            require(left > 0, "R24_GRANT_EXPIRED")
            sock.settimeout(min(left, 0.05))
            require(sock.send(frame) == len(frame)
                    and time.monotonic_ns() < exchange.deadline_ns,
                    "R24_GRANT_SEND")
        exchange._state = "GRANTED"
        emit("GRANT_SENT")

    def require_granted(self):
        # Prevent even an unexpectedly clean child exit from being
        # represented as completed hosted inference without a final grant.
        require(self.exchange._state == "GRANTED", "R18_POST_NOT_GRANTED")
        if self.grant_policy is not None:
            self.grant_policy.check_live()



class LocalAdmissionMonitor(HostedAdmissionMonitor):
    """Same retained provider witness and grant boundary, local policy only."""
    _exchange_type = LocalOriginalAdmissionExchange

    def __init__(self, exchange, trial, *, runtime_fd, grant_policy):
        from first_light_supervisor_r20 import LocalGrantPolicy
        from h14d_resource_witness import LOCAL_PROFILES
        require(type(grant_policy) is LocalGrantPolicy
                and grant_policy._arm_checked
                and type(exchange) is LocalOriginalAdmissionExchange
                and exchange.original._resource_profile in LOCAL_PROFILES
                and exchange.original._resource_profile == grant_policy.inp.resource_profile,
                "R40_LOCAL_GRANT_POLICY")
        super().__init__(exchange, trial, runtime_fd=runtime_fd,
                         grant_policy=grant_policy)
