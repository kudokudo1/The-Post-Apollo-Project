"""R13: actual original child gate and pidfd retirement for the hosted trial.

Trusted single-threaded supervisor only. No CLI, native provider launch,
admission, namespace policy, or new resource manager. Heart owns the pinned
inner/outer scopes; Spirit independently authorizes actual progression.
"""
from contextlib import ExitStack
import errno
import fcntl
import stat
import os
import re
import select
import signal
import socket
import threading
import time

from h14d_resource_witness import (Reader, I5, Hold, require, _read,
    HOSTED_PROFILE, LOCAL_PROFILE, DEVELOPMENT_PROFILE, LOCAL_PROFILES, LOCAL_PARENT)

_UNIT = re.compile(r"forest-first-light-[0-9a-f]{32}\.service\Z", re.ASCII)
_CONTROLLERS = {b"cpu", b"cpuset", b"memory", b"pids"}
PREFIX_NS = 1_000_000_000
STOP_NS = 50_000_000_000
FINAL_NS = 60_000_000_000
TERMINAL_RETIRE_NS = 2_000_000_000


def _write(fd, name, value):
    handle = os.open(name, os.O_WRONLY | os.O_CLOEXEC | os.O_NOFOLLOW,
                     dir_fd=fd)
    try:
        require(os.write(handle, value) == len(value), "R13_CONTROL_WRITE")
    finally:
        os.close(handle)


def _membership(pid, parts):
    expected = b"0::/" + "/".join(parts).encode("ascii")
    with open("/proc/%d/cgroup" % pid, "rb") as source:
        require(source.read(4097).strip() == expected, "R13_MEMBERSHIP")


def _unit_pattern(profile):
    require(type(profile) is str and profile in (HOSTED_PROFILE, *LOCAL_PROFILES),
            "RESOURCE_PROFILE_INVALID")
    return _UNIT if profile == HOSTED_PROFILE else LOCAL_PARENT


def _trial_profile(child, trial):
    """Bind all observations to the original child and exact dedicated scope.

    The same profile follows placement, prefix, active samples and final
    retirement. No local fallback when the hosted resource check refuses.
    """
    profile = getattr(child, "_resource_profile", HOSTED_PROFILE)
    pattern = _unit_pattern(profile)
    outer, inner = trial.outer, trial.inner
    if isinstance(outer, Reader) or isinstance(inner, Reader) or profile in LOCAL_PROFILES:
        require(type(outer) is Reader and type(inner) is Reader
                and outer.leaf and inner.leaf
                and outer.profile == inner.profile == profile
                and len(outer.parts) == 3 and outer.parts[0] == "system.slice"
                and pattern.fullmatch(outer.parts[1])
                and outer.parts[2] == "trial"
                and inner.parts == (*outer.parts, "payload")
                and inner.expected[:-1] == outer.expected,
                "R13_SCOPE_JOIN")
    return profile


def prepare_supervisor_parent(unit, *, profile=HOSTED_PROFILE):
    """Move only this trusted supervisor into its fresh management sibling.

    Caller must have created and independently verified the original exclusive
    delegated systemd service. No systemd-run invocation or privilege change
    here. Refusal is spent; caller retains original unit for disposal.
    """
    pattern = _unit_pattern(profile)
    require(type(unit) is str and pattern.fullmatch(unit)
            and os.geteuid() == 0 and threading.active_count() == 1,
            "R13_SUPERVISOR_SCOPE")
    parts = ("system.slice", unit)
    pid = os.getpid()
    _membership(pid, parts)
    mount = I5._mount()
    with ExitStack() as stack:
        fds = []
        for i in (1, 2):
            fd = I5._open_group(parts[:i])
            stack.callback(os.close, fd)
            fds.append(fd)
        parent = fds[-1]
        require(_read(parent, "cgroup.procs").split() == [str(pid).encode()]
                and _read(parent, "cgroup.type", 64).strip() == b"domain"
                and _CONTROLLERS <= set(_read(parent, "cgroup.controllers").split())
                and not _read(parent, "cgroup.subtree_control").strip()
                and not any(os.path.isdir("/proc/self/fd/%d/%s" % (parent, n))
                            for n in os.listdir(parent)), "R13_PARENT_NOT_FRESH")
        os.mkdir("management", dir_fd=parent)
        management = os.open("management", I5._DIR_FLAGS, dir_fd=parent)
        stack.callback(os.close, management)
        _write(management, "cgroup.procs", str(pid).encode())
        _membership(pid, (*parts, "management"))
        require(not _read(parent, "cgroup.procs").strip(), "R13_PARENT_NOT_EMPTY")
        _write(parent, "cgroup.subtree_control", b"+cpu +cpuset +memory +pids")
        require(_CONTROLLERS <= set(_read(parent, "cgroup.subtree_control").split())
                and I5._mount() == mount, "R13_DELEGATION")
        # The service owner must retain this Reader through Heart setup.
        expected = tuple(I5._identity(fd) for fd in fds)
        return Reader("/" + "/".join(parts), expected, leaf=False, profile=profile)


def _until(fd, end_ns):
    left = end_ns - time.monotonic_ns()
    require(left > 0, "R13_DEADLINE")
    ready, _, _ = select.select([fd], [], [], left / 1e9)
    require(bool(ready) and time.monotonic_ns() < end_ns, "R13_DEADLINE")


def _expect(fd, marker, end_ns):
    _until(fd, end_ns)
    require(os.read(fd, 1) == marker, "R13_GATE_CLOSED")


def _open_fds():
    result = set()
    for name in os.listdir("/proc/self/fd"):
        fd = int(name)
        try:
            os.fstat(fd)
        except OSError as exc:
            # listdir itself opens and then closes its enumeration FD.
            if exc.errno != errno.EBADF:
                raise
        else:
            result.add(fd)
    return result


def _close_except(keep):
    for fd in _open_fds() - keep:
        # Unexpected close failures are fatal, not silently ignored.
        os.close(fd)
    require(_open_fds() == keep, "R13_FD_SET")


def _pipe_identity(fd, access):
    st = os.fstat(fd)
    require(stat.S_ISFIFO(st.st_mode)
            and fcntl.fcntl(fd, fcntl.F_GETFL) & os.O_ACCMODE == access
            and not os.get_inheritable(fd), "R13_HANDSHAKE_FD")
    return st.st_dev, st.st_ino


def _kernel_abstract(name):
    # Linux SO_PASSCRED autobind: NUL plus five lowercase hex bytes.
    # This shape is not identity or authority.
    return type(name) is bytes and re.fullmatch(rb"\x00[0-9a-f]{5}", name) is not None


def _admission_identities(client_fds, *, peer_autobound=False):
    require(type(client_fds) is tuple and len(client_fds) in (0, 1),
            "R13_ADMISSION_FDS")
    if not client_fds:
        return ()
    fd, = client_fds
    require(type(fd) is int and fd > 2 and not os.get_inheritable(fd),
            "R13_ADMISSION_FDS")
    st = os.fstat(fd)
    require(stat.S_ISSOCK(st.st_mode)
            and fcntl.fcntl(fd, fcntl.F_GETFL) & os.O_ACCMODE == os.O_RDWR,
            "R13_ADMISSION_FDS")
    # Borrow the original descriptor; never duplicate it or assume peer
    # credentials from the creation-time socketpair prove current sender.
    sock = socket.socket(fileno=fd)
    try:
        require(sock.family == socket.AF_UNIX
                and sock.getsockopt(socket.SOL_SOCKET, socket.SO_TYPE) == socket.SOCK_SEQPACKET
                and sock.getsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED) == 1
                and sock.getsockname() == ""
                and (sock.getpeername() == "" or
                     (peer_autobound and _kernel_abstract(sock.getpeername()))),
                "R13_ADMISSION_SOCKET")
    finally:
        sock.detach()
    return ((st.st_dev, st.st_ino),)


def _verify_child_fds(gate, ready, identities, client_fds=(), admission_ids=(), *, peer_autobound=False):
    keep = {0, 1, 2, gate}
    require(gate > 2 and _pipe_identity(gate, os.O_RDONLY) == identities[0],
            "R13_HANDSHAKE_FD")
    if ready is not None:
        require(ready > 2 and ready != gate
                and _pipe_identity(ready, os.O_WRONLY) == identities[1],
                "R13_HANDSHAKE_FD")
        keep.add(ready)
    require(not (keep & set(client_fds))
            and _admission_identities(client_fds, peer_autobound=peer_autobound) == admission_ids,
            "R13_ADMISSION_FDS")
    keep.update(client_fds)
    require(_open_fds() == keep, "R13_FD_SET")
    for fd in (0, 1, 2):
        st = os.fstat(fd)
        require(stat.S_ISCHR(st.st_mode) and os.major(st.st_rdev) == 1
                and os.minor(st.st_rdev) == 3
                and fcntl.fcntl(fd, fcntl.F_GETFL) & os.O_ACCMODE == os.O_RDWR,
                "R13_STDIO_FD")


def _sanitize_child_fds(gate, ready, client_fds=()):
    require(gate > 2 and ready > 2 and gate != ready, "R13_HANDSHAKE_FD")
    identities = (_pipe_identity(gate, os.O_RDONLY),
                  _pipe_identity(ready, os.O_WRONLY))
    require(identities[0] != identities[1], "R13_HANDSHAKE_FD")
    # Install null stdio before closing the rest, including inherited
    # host sockets, cgroup writers and any other non-handshake handle.
    null = os.open("/dev/null", os.O_RDWR | os.O_CLOEXEC | os.O_NOFOLLOW)
    try:
        for fd in (0, 1, 2):
            if fd != null:
                os.dup2(null, fd)
    finally:
        if null > 2:
            os.close(null)
    admission_ids = _admission_identities(client_fds)
    require(len(set((*identities, *admission_ids))) == 2 + len(admission_ids)
            and not ({0, 1, 2, gate, ready} & set(client_fds)),
            "R13_ADMISSION_FDS")
    _close_except({0, 1, 2, gate, ready, *client_fds})
    _verify_child_fds(gate, ready, identities, client_fds, admission_ids)
    return identities, admission_ids


def _child(gate, ready, deadline, setup, run, client_fds=(), stop_ns=None):
    # Trusted internal Python; no arbitrary payload sandbox. Optional
    # admission socket is for the original B2 owner, not Ollama.
    payload = False
    try:
        identities, admission_ids = _sanitize_child_fds(gate, ready, client_fds)
        _expect(gate, b"P", deadline)
        setup()  # Trusted namespace/UID setup, never provider progression.
        _verify_child_fds(gate, ready, identities, client_fds, admission_ids)
        require(os.write(ready, b"R") == 1, "R13_GATE_WRITE")
        os.close(ready)
        _expect(gate, b"G", deadline)
        _verify_child_fds(gate, None, identities, client_fds, admission_ids,
                          peer_autobound=True)
        os.close(gate)
        require(_open_fds() == {0, 1, 2, *client_fds}
                and _admission_identities(client_fds, peer_autobound=True) == admission_ids,
                "R13_FD_SET")
        # No approval is issued here. The future fixed B2 client must
        # implement bounded one-use admission; offline tests use benign bytes.
        payload = True
        if stop_ns is None:
            run(*client_fds)
        else:
            run(*client_fds, stop_ns)
        os._exit(0)
    except BaseException as exc:
        if stop_ns is not None:
            from first_light_diagnostics_r25 import child_exit
            os._exit(child_exit(exc, payload=payload))
        os._exit(2)


class GatedOriginal:
    """One real child with independent placement and progression barriers.

    Not an admission issuer: only the trusted supervisor may call release,
    after Heart prefix and independent Spirit evidence. The supervisor must
    retain outer cgroup.kill for descendants and a hard stop timer; pidfd
    retirement alone is only proof of this direct child.
    """
    def __init__(self, *, setup, run, admission_socket=False, hosted_deadline=False,
                 resource_profile=HOSTED_PROFILE):
        _unit_pattern(resource_profile)
        require(threading.active_count() == 1 and callable(setup) and callable(run)
                and type(admission_socket) is bool and type(hosted_deadline) is bool
                and (not hosted_deadline or admission_socket), "R13_OWNER")
        self.owner = threading.current_thread()
        self._resource_profile = resource_profile
        self.launch_ns = time.monotonic_ns()
        self.prefix_ns = self.launch_ns + PREFIX_NS
        self.stop_ns = self.launch_ns + STOP_NS
        self.final_ns = self.launch_ns + FINAL_NS
        self.inner = None
        self.watchdog = None
        self.phase = "GATED"
        self.status = None
        self.gate = self.ready = self.pidfd = None
        self.admission_control = None
        self.admission_child_fds = ()
        self.admission_child_identity = None
        self.admission_parent_identity = None
        opened = []
        def pipe():
            pair = os.pipe2(os.O_CLOEXEC)
            opened.extend(pair)
            return pair
        try:
            gate_r, gate_w = pipe()
            ready_r, ready_w = pipe()
            client_fds = ()
            if admission_socket:
                parent_sock, child_sock = socket.socketpair(
                    socket.AF_UNIX, socket.SOCK_SEQPACKET | socket.SOCK_CLOEXEC)
                try:
                    for sock in (parent_sock, child_sock):
                        sock.setsockopt(socket.SOL_SOCKET, socket.SO_PASSCRED, 1)
                    parent_fd = parent_sock.detach()
                    opened.append(parent_fd)
                    child_fd = child_sock.detach()
                    opened.append(child_fd)
                finally:
                    parent_sock.close()
                    child_sock.close()
                client_fds = (child_fd,)
                self.admission_control = parent_fd
                self.admission_child_fds = client_fds
                self.admission_child_identity, = _admission_identities(client_fds)
                self.admission_parent_identity, = _admission_identities((parent_fd,))
                require(self.admission_child_identity != self.admission_parent_identity,
                        "R13_ADMISSION_FDS")
            pid = os.fork()
        except BaseException:
            for fd in opened:
                os.close(fd)
            raise
        if pid == 0:
            # Sanitizer closes every complementary endpoint and unrelated FD.
            _child(gate_r, ready_w, self.prefix_ns, setup, run, client_fds,
                   self.stop_ns if hosted_deadline else None)
        os.close(gate_r)
        os.close(ready_w)
        for fd in client_fds:
            os.close(fd)
        self.pid = pid
        self.gate, self.ready = gate_w, ready_r
        try:
            self.pidfd = os.pidfd_open(pid)
        except BaseException:
            # Original unreaped direct child cannot be PID-reused. Close
            # gate first, then terminate and reap it; no provider release.
            self._close_pipe("gate")
            self._close_pipe("ready")
            self._close_admission()
            try:
                os.kill(pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            os.waitpid(pid, 0)
            raise

    def _owner(self):
        require(threading.current_thread() is self.owner, "R13_OWNER")

    def _close_pipe(self, name):
        fd = getattr(self, name)
        if fd is not None:
            setattr(self, name, None)
            os.close(fd)

    def _close_admission(self):
        self._close_pipe("admission_control")

    def _check_placement(self):
        inner = self.inner
        require(type(inner) is Reader and inner.leaf and len(inner.parts) == 4
                and inner.parts[0] == "system.slice"
                and inner.profile == self._resource_profile
                and _unit_pattern(self._resource_profile).fullmatch(inner.parts[1])
                and inner.parts[2:] == ("trial", "payload"),
                "R13_INNER_SCOPE")
        inner._check()
        _membership(self.pid, inner.parts)
        require(_read(inner.fds[-1], "cgroup.procs").split()
                == [str(self.pid).encode()], "R13_INNER_MEMBERS")

    def place_and_setup(self, inner):
        self._owner()
        require(self.phase == "GATED" and time.monotonic_ns() < self.prefix_ns,
                "R13_ORIGINAL_SPENT")
        self.phase = "PLACEMENT_HOLD"
        require(type(inner) is Reader and inner.leaf and len(inner.parts) == 4
                and inner.parts[0] == "system.slice"
                and inner.profile == self._resource_profile
                and _unit_pattern(self._resource_profile).fullmatch(inner.parts[1])
                and inner.parts[2:] == ("trial", "payload"), "R13_INNER_SCOPE")
        inner._check()
        require(not _read(inner.fds[-1], "cgroup.procs").strip(),
                "R13_INNER_NOT_EMPTY")
        _write(inner.fds[-1], "cgroup.procs", str(self.pid).encode())
        self.inner = inner
        self._check_placement()
        require(os.write(self.gate, b"P") == 1, "R13_GATE_WRITE")
        _expect(self.ready, b"R", self.prefix_ns)
        _expect(self.ready, b"", self.prefix_ns)
        self._close_pipe("ready")
        self._check_placement()
        self.phase = "SETUP_COMPLETE"

    def release(self):
        self._owner()
        require(self.phase == "SETUP_COMPLETE"
                and time.monotonic_ns() < self.prefix_ns, "R13_ORIGINAL_SPENT")
        # Caller owns actual Heart/Spirit authorization at this boundary.
        self.phase = "RELEASE_SPENT"
        self._check_placement()
        self._require_watchdog()
        require(time.monotonic_ns() < self.prefix_ns, "R13_DEADLINE")
        require(os.write(self.gate, b"G") == 1, "R13_GATE_WRITE")
        self._close_pipe("gate")

    def _require_watchdog(self):
        require(self.watchdog is not None and self.watchdog.child is self,
                "R13_WATCHDOG_REQUIRED")
        self.watchdog.check_armed()

    def abort(self):
        """Terminate direct child through original pidfd, never a recycled PID."""
        self._owner()
        self._close_pipe("gate")
        self._close_pipe("ready")
        self._close_admission()
        if self.pidfd is not None and self.status is None:
            try:
                signal.pidfd_send_signal(self.pidfd, signal.SIGKILL)
            except ProcessLookupError:
                pass
        self.phase = "ABORTED" if self.status is None else "REAPED"

    def reap(self, deadline_ns):
        self._owner()
        require(self.status is None and self.pidfd is not None
                and type(deadline_ns) is int and deadline_ns <= self.final_ns,
                "R13_REAP_SCOPE")
        _until(self.pidfd, deadline_ns)
        pid, status = os.waitpid(self.pid, os.WNOHANG)
        require(pid == self.pid, "R13_ORIGINAL_NOT_REAPED")
        self.status = os.waitstatus_to_exitcode(status)
        self.phase = "REAPED"
        self._close_pipe("gate")
        self._close_pipe("ready")
        self._close_admission()
        self._close_pipe("pidfd")
        return self.status


def observe_prefix(child, parent, trial, parent_sample, baseline, *, selected):
    """Actual retained Heart sample before release; never grants admission."""
    from h14d_resource_witness import validate_prefix
    child._owner()
    profile = _trial_profile(child, trial)
    require(child.phase == "SETUP_COMPLETE" and child.inner is trial.inner
            and (not isinstance(parent, Reader) or parent.profile == profile)
            and trial.outer.expected[:-1] == parent.expected
            and trial.inner.expected[:-1] == trial.outer.expected,
            "R13_SCOPE_JOIN")
    parent._check()
    trial.inner._check()
    trial.outer._check()
    first = trial.outer.sample()
    validate_prefix(parent_sample, first, selected=selected,
                    launch_ns=child.launch_ns,
                    expected_leaf=trial.outer.expected[-1],
                    scope="RETAINED_OUTER", baseline=baseline, profile=profile)
    require(time.monotonic_ns() < child.prefix_ns, "R13_PREFIX_LATE")
    return first


def _kill_original_scope(trial):
    # Heart opens cgroup.kill on the original retained outer before launch.
    trial.outer._check()
    require(os.write(trial.kill_fd, b"1") == 1, "R13_SCOPE_KILL")



def _empty_original(trial):
    """Heart owns original occupancy checks, including after audit loss."""
    return trial.outer.retirement_empty()


def _watchdog_worker(control, ack, kill_fd, child_pidfd, stop_ns):
    """Independent process: parent EOF/deadline kills original scope.

    Only these four descriptors survive; no network, command or path input.
    Exit 0 disarmed, 1 stop attempted successfully, 2 unknown/failure.
    """
    try:
        _close_except({control, ack, kill_fd, child_pidfd})
        require(os.write(ack, b"A") == 1, "R13_WATCHDOG_ACK")
        os.close(ack)
        left = max(0, stop_ns - time.monotonic_ns())
        readable, _, _ = select.select([control], [], [], left / 1e9)
        if (readable and os.read(control, 1) == b"D"
                and time.monotonic_ns() < stop_ns):
            os._exit(0)
    except BaseException:
        pass
    # No path re-resolution; this is the already pinned original kill FD.
    # Try the direct original as well even if the scope write fails.
    ok = True
    try:
        ok = os.write(kill_fd, b"1") == 1
    except BaseException:
        ok = False
    try:
        signal.pidfd_send_signal(child_pidfd, signal.SIGKILL)
    except ProcessLookupError:
        pass
    except BaseException:
        ok = False
    os._exit(1 if ok else 2)


class OriginalWatchdog:
    """Trusted sibling process, armed before payload progression.

    The systemd unit remains the external backstop. A watchdog kill request
    is not final empty/terminal evidence, and a stuck kernel write is not
    bounded by a Python clock.
    """
    def __init__(self, child, trial):
        child._owner()
        require(child.phase == "SETUP_COMPLETE" and child.watchdog is None
                and child.inner is trial.inner
                and threading.active_count() == 1,
                "R13_WATCHDOG_SCOPE")
        child._check_placement()
        trial.outer._check()
        require(trial.inner.expected[:-1] == trial.outer.expected,
                "R13_WATCHDOG_SCOPE")
        check = os.open("cgroup.kill", os.O_WRONLY | os.O_NOFOLLOW | os.O_CLOEXEC,
                        dir_fd=trial.outer.fds[-1])
        try:
            require(I5._identity(check) == I5._identity(trial.kill_fd)
                    and fcntl.fcntl(trial.kill_fd, fcntl.F_GETFL)
                    & os.O_ACCMODE == os.O_WRONLY, "R13_WATCHDOG_KILL_FD")
        finally:
            os.close(check)
        self.child, self.trial = child, trial
        self.control = self.pidfd = None
        self.status = None
        control_r, control_w = os.pipe2(os.O_CLOEXEC)
        try:
            ack_r, ack_w = os.pipe2(os.O_CLOEXEC)
        except BaseException:
            os.close(control_r)
            os.close(control_w)
            raise
        try:
            pid = os.fork()
        except BaseException:
            for fd in (control_r, control_w, ack_r, ack_w):
                os.close(fd)
            raise
        if pid == 0:
            os.close(control_w)
            os.close(ack_r)
            _watchdog_worker(control_r, ack_w, trial.kill_fd, child.pidfd,
                             child.stop_ns)
        os.close(control_r)
        os.close(ack_w)
        self.pid = pid
        self.control = control_w
        child.watchdog = self  # Retain even if arming fails; no second arm.
        try:
            self.pidfd = os.pidfd_open(pid)
            _expect(ack_r, b"A", child.prefix_ns)
            _expect(ack_r, b"", child.prefix_ns)
            self.check_armed()
        except BaseException:
            self.trigger()
            raise
        finally:
            os.close(ack_r)

    def check_armed(self):
        self.child._owner()
        require(self.control is not None and self.pidfd is not None
                and self.status is None
                and time.monotonic_ns() < self.child.stop_ns
                and not select.select([self.pidfd], [], [], 0)[0],
                "R13_WATCHDOG_NOT_ARMED")

    def trigger(self):
        self.child._owner()
        if self.control is not None:
            fd, self.control = self.control, None
            os.close(fd)  # EOF independently requests original kill.

    def finish(self):
        """Disarm only after original direct reap and retained empty read."""
        self.child._owner()
        require(self.child.status is not None and _empty_original(self.trial),
                "R13_WATCHDOG_RETIREMENT_UNKNOWN")
        if self.status is not None:
            return self.status
        if self.control is not None:
            try:
                require(os.write(self.control, b"D") == 1, "R13_WATCHDOG_DISARM")
            except BrokenPipeError:
                pass  # Already fired/exited; inspect original status.
            finally:
                self.trigger()
        require(self.pidfd is not None, "R13_WATCHDOG_IDENTITY_UNKNOWN")
        _until(self.pidfd, self.child.final_ns)
        pid, status = os.waitpid(self.pid, os.WNOHANG)
        require(pid == self.pid, "R13_WATCHDOG_NOT_REAPED")
        self.status = os.waitstatus_to_exitcode(status)
        os.close(self.pidfd)
        self.pidfd = None
        return self.status


def retire_original(child, trial):
    """Cancel original whole subtree and reap direct child, retain readers.

    Even if the scope kill fails, attempt original pidfd termination.
    No disposal or success claim from the kill write or direct reap alone.
    """
    child._owner()
    if child.watchdog is not None:
        child.watchdog.trigger()
    try:
        _kill_original_scope(trial)
    finally:
        if child.status is None:
            child.abort()
            child.reap(child.final_ns)
    while time.monotonic_ns() < child.final_ns:
        if _empty_original(trial) and time.monotonic_ns() <= child.final_ns:
            if child.watchdog is not None:
                child.watchdog.finish()
            if getattr(child, "hosted_diagnostic", False) is True:
                from first_light_diagnostics_r25 import emit, report_child_exit
                report_child_exit(child.status)
                emit("CHILD_EMPTY")
            return {"status": "EMPTY_AFTER_FAILURE",
                    "full_resource_audit": False,
                    "child_exit": child.status}
        time.sleep(0.05)
    raise Hold("R13_SCOPE_RETIREMENT_UNKNOWN")


def _complete_retirement(child, trial, parent_sample, samples, *, selected,
                         cancelled):
    """Retire only the retained original subtree after clean payload exit.

    Normal provider teardown may leave a runner in the same cgroup. A clean
    direct child is necessary, not sufficient. Keep the independent watchdog
    armed, validate every accounting sample, and use the existing pinned kill
    handle at most once here. No renewed deadline or success on kill alone.
    """
    from h14d_resource_witness import validate_next_sample, MAX_SAMPLES
    child._owner()
    profile = _trial_profile(child, trial)
    require(child.status == 0 and child.phase == "REAPED"
            and child.inner is trial.inner, "R13_REAP_SCOPE")
    terminal_ns = time.monotonic_ns()
    deadline = min(child.stop_ns, terminal_ns + TERMINAL_RETIRE_NS)
    expected = trial.outer.expected[-1]
    killed = False
    while True:
        require(not cancelled.is_set(), "R13_STOP_REQUESTED")
        require(time.monotonic_ns() < deadline, "R13_DESCENDANTS_REMAIN")
        sample = trial.outer.sample()
        require(sample.start_ns >= terminal_ns
                and sample.end_ns <= deadline
                and time.monotonic_ns() < deadline
                and not cancelled.is_set(), "R13_DESCENDANTS_REMAIN")
        validate_next_sample(parent_sample, samples[-1], sample,
                             selected=selected, launch_ns=child.launch_ns,
                             expected_leaf=expected, profile=profile)
        require(len(samples) < MAX_SAMPLES, "R13_SAMPLE_CONTINUITY")
        samples.append(sample)
        if sample.populated == 0 and sample.levels[-1].tasks == 0:
            return
        require(len(samples) < MAX_SAMPLES, "R13_SAMPLE_CONTINUITY")
        if not killed:
            # Unlike a numeric PID/process group, the retained cgroup covers
            # descendants that fork or create a new session. The direct
            # payload has already recorded its provisional result and exited.
            _kill_original_scope(trial)
            killed = True
            if getattr(child, "hosted_diagnostic", False) is True:
                from first_light_diagnostics_r25 import emit
                emit("TERMINAL_SCOPE_KILL")
        time.sleep(min(0.05, max(0, deadline-time.monotonic_ns())/1e9))


def monitor_original(child, trial, parent_sample, baseline, first, *, selected,
                     cancelled, admission=None):
    """Monitor one already released original; no independent admission issuer.

    The caller retains exact prefix and independently authorized release.
    Poll original pidfd and Heart Reader, stop by original deadline or on
    cancellation/refusal. This is a bounded cooperative supervisor loop,
    not a hard real-time watchdog against a hung supervisor/kernel read.
    Caller retains the outer scope on every unknown outcome.
    """
    child._owner()
    require(child.phase == "RELEASE_SPENT" and child.inner is trial.inner
            and type(cancelled) is threading.Event, "R13_MONITOR_SCOPE")
    samples = [first]
    expected = trial.outer.expected[-1]
    try:
        profile = _trial_profile(child, trial)
        if admission is not None:
            # Exact profile-specific monitor; never a generic callback.
            from first_light_supervisor_r17 import HostedAdmissionMonitor, LocalAdmissionMonitor
            monitor_type = HostedAdmissionMonitor if profile == HOSTED_PROFILE else LocalAdmissionMonitor
            require(type(admission) is monitor_type
                    and admission.exchange.original is child
                    and admission.trial is trial, "R18_MONITOR_ADMISSION")
        from h14d_resource_witness import (evaluate, validate_next_sample,
                                           validate_prefix, MAX_SAMPLES)
        child._require_watchdog()
        validate_prefix(parent_sample, first, selected=selected,
                        launch_ns=child.launch_ns, expected_leaf=expected,
                        scope="RETAINED_OUTER", baseline=baseline, profile=profile)
        while True:
            now = time.monotonic_ns()
            require(now < child.stop_ns and not cancelled.is_set(),
                    "R13_STOP_REQUESTED")
            ready, _, _ = select.select([child.pidfd], [], [],
                                        min(0.5, (child.stop_ns - now) / 1e9))
            if ready:
                if admission is not None:
                    admission.require_granted()
                require(child.reap(child.final_ns) == 0, "R13_CHILD_FAILED")
                if getattr(child, "hosted_diagnostic", False) is True:
                    from first_light_diagnostics_r25 import emit
                    emit("PAYLOAD_COMMIT_RECORDED")
                _complete_retirement(child, trial, parent_sample, samples,
                                     selected=selected, cancelled=cancelled)
                break
            sample = trial.outer.sample()
            validate_next_sample(parent_sample, samples[-1], sample,
                                 selected=selected, launch_ns=child.launch_ns,
                                 expected_leaf=expected, profile=profile)
            require(sample.populated == 1 and sample.levels[-1].tasks > 0
                    and len(samples) < MAX_SAMPLES - 1,
                    "R13_SAMPLE_CONTINUITY")
            samples.append(sample)
            if admission is not None:
                # Same original sample, no clock renewal or alternate loop.
                require(not cancelled.is_set() and time.monotonic_ns() < child.stop_ns,
                        "R13_STOP_REQUESTED")
                admission.observe_after_sample(sample)
        result = evaluate(parent_sample, tuple(samples), selected=selected,
                          launch_ns=child.launch_ns, expected_leaf=expected,
                          scope="RETAINED_OUTER", baseline=baseline, profile=profile)
        require(child.watchdog.finish() == 0, "R13_WATCHDOG_FIRED")
        return result
    except BaseException as exc:
        # Publish fixed primary evidence before retirement can mask it.
        # Cleanup remains mandatory even if reporting unexpectedly fails.
        diagnostic = getattr(child, "hosted_diagnostic", False) is True
        try:
            if diagnostic:
                from first_light_diagnostics_r25 import report_primary
                report_primary(exc)
        finally:
            try:
                retire_original(child, trial)
            except BaseException as cleanup:
                if diagnostic:
                    from first_light_diagnostics_r25 import report_cleanup
                    report_cleanup(cleanup)
                raise
        raise
