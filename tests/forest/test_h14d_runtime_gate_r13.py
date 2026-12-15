"""Actual benign fork/pipe/pidfd witness; no native provider or cgroup write."""
from pathlib import Path
import os
import socket
import struct
import tempfile
import time
import unittest
from unittest.mock import patch
import h14d_runtime_gate_r13 as gate


class GateTests(unittest.TestCase):
    def make(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        mark = Path(tmp.name) / "ran"
        child = gate.GatedOriginal(setup=lambda: None,
                                   run=lambda: mark.write_text("ran"))
        def cleanup():
            if child.status is None:
                child.abort()
                child.reap(child.final_ns)
        self.addCleanup(cleanup)
        return child, mark

    def test_unplaced_release_refused_and_original_reaped(self):
        child, mark = self.make()
        with self.assertRaisesRegex(gate.Hold, "R13_ORIGINAL_SPENT"):
            child.release()
        self.assertFalse(mark.exists())
        child.abort()
        self.assertNotEqual(child.reap(child.final_ns), 0)
        self.assertFalse(mark.exists())

    def test_actual_two_barrier_child_with_synthetic_placement_only(self):
        child, mark = self.make()
        # Exercise real gates, not pretend cgroup placement or admission.
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        self.assertFalse(mark.exists())
        with patch.object(child, "_check_placement"), patch.object(child, "_require_watchdog"):
            child.release()
        self.assertEqual(child.reap(child.final_ns), 0)
        self.assertEqual(mark.read_text(), "ran")
        with self.assertRaises(gate.Hold):
            child.release()

    def test_invalid_scope_never_places_or_progresses(self):
        child, mark = self.make()
        with self.assertRaisesRegex(gate.Hold, "R13_INNER_SCOPE"):
            child.place_and_setup(None)
        self.assertFalse(mark.exists())
        child.abort()
        child.reap(child.final_ns)
        self.assertFalse(mark.exists())

    def test_supervisor_rejects_nonunit(self):
        with self.assertRaisesRegex(gate.Hold, "R13_SUPERVISOR_SCOPE"):
            gate.prepare_supervisor_parent("ollama.service")

    def test_supervisor_parent_retains_selected_heart_profile(self):
        from unittest.mock import Mock
        controllers = b"cpu cpuset memory pids"
        for prefix, kwargs, expected_profile in (
                ("forest-first-light-", {}, gate.HOSTED_PROFILE),
                ("forest-local-first-light-", {"profile": gate.LOCAL_PROFILE},
                 gate.LOCAL_PROFILE)):
            unit = prefix + "a"*32 + ".service"
            with self.subTest(profile=expected_profile), gate.ExitStack() as stack:
                # All kernel and cgroup operations are synthetic; the returned
                # Heart Reader and its profile validation are real.
                stack.enter_context(patch.multiple(
                    gate.os, geteuid=Mock(return_value=0), getpid=Mock(return_value=42),
                    listdir=Mock(return_value=[]), mkdir=Mock(),
                    open=Mock(return_value=13), close=Mock()))
                stack.enter_context(patch.object(gate.threading, "active_count",
                                                 return_value=1))
                stack.enter_context(patch.object(gate, "_membership"))
                stack.enter_context(patch.object(gate, "_write"))
                stack.enter_context(patch.object(gate.I5, "_mount", return_value=1))
                stack.enter_context(patch.object(gate.I5, "_open_group",
                                                 side_effect=[11, 12]))
                stack.enter_context(patch.object(gate.I5, "_identity",
                                                 side_effect=[(1, 11), (1, 12)]))
                stack.enter_context(patch.object(gate, "_read", side_effect=[
                    b"42", b"domain", controllers, b"", b"", controllers]))
                reader = gate.prepare_supervisor_parent(unit, **kwargs)
                self.assertIs(type(reader), gate.Reader)
                self.assertEqual(reader.profile, expected_profile)
                self.assertEqual(reader.parts, ("system.slice", unit))
                self.assertEqual(reader.expected, ((1, 11), (1, 12)))
                self.assertFalse(reader.leaf)

    def test_exact_profile_unit_and_inner_placement_separation(self):
        hosted = "forest-first-light-"+"a"*32+".service"
        local = "forest-local-first-light-"+"a"*32+".service"
        for unit, profile in ((hosted,gate.LOCAL_PROFILE),(local,gate.HOSTED_PROFILE),
                              ("ollama.service",gate.LOCAL_PROFILE)):
            with patch.object(gate,"_membership") as membership:
                with self.assertRaisesRegex(gate.Hold,"R13_SUPERVISOR_SCOPE"):
                    gate.prepare_supervisor_parent(unit,profile=profile)
                membership.assert_not_called()
        for profile,wrong in ((gate.HOSTED_PROFILE,local),(gate.LOCAL_PROFILE,hosted)):
            child=gate.GatedOriginal(setup=lambda:None,run=lambda:None,
                                     resource_profile=profile)
            self.addCleanup(lambda ch=child:(ch.abort(),ch.reap(ch.final_ns))
                            if ch.status is None else None)
            inner=gate.Reader("/system.slice/"+wrong+"/trial/payload",
                ((1,10),(1,11),(1,12),(1,13)),leaf=True)
            with patch.object(inner,"_check") as check, patch.object(gate,"_write") as write:
                with self.assertRaisesRegex(gate.Hold,"R13_INNER_SCOPE"):
                    child.place_and_setup(inner)
                check.assert_not_called()
                write.assert_not_called()

    def test_local_monitor_uses_heart_profile_from_prefix_to_terminal(self):
        from dataclasses import replace
        from types import SimpleNamespace
        from unittest.mock import Mock
        import threading
        import test_h14d_resource_witness as resource
        fixture=resource.ResourceWitnessTests()
        fixture.setUp()
        local="forest-local-first-light-"+"a"*32+".service"
        # Real validators use benign sample data; retained Reader handles,
        # kernel placement and clock are synthetic, no cgroup writes.
        outer=gate.Reader("/system.slice/"+local+"/trial",
            ((1,9),(1,10),(1,11)),leaf=True,profile=gate.LOCAL_PROFILE)
        inner=gate.Reader("/system.slice/"+local+"/trial/payload",
            (*outer.expected,(1,12)),leaf=True,profile=gate.LOCAL_PROFILE)
        # Match actual retained hierarchy: slice, service, trial.
        slice_level=replace(fixture.ancestor,identity=(1,9))
        parent=replace(fixture.parent,levels=(slice_level,*fixture.parent.levels))
        empty=fixture.outer_baseline()
        baseline=replace(empty,levels=(slice_level,*empty.levels))
        first=replace(fixture.active,host_available_mib=4096,
                      levels=(slice_level,*fixture.active.levels))
        final=replace(fixture.final,host_available_mib=4096,
                      levels=(slice_level,*fixture.final.levels))
        clock=[450]
        child=SimpleNamespace(_resource_profile=gate.LOCAL_PROFILE,
            phase="RELEASE_SPENT",inner=inner,launch_ns=200,stop_ns=1_000_000_000,
            final_ns=2_000_000_000,pidfd=99,status=None,
            _owner=Mock(),_require_watchdog=Mock(),watchdog=Mock())
        child.watchdog.finish.return_value=0
        def reap(deadline):
            child.phase,child.status="REAPED",0
            return 0
        child.reap=reap
        def terminal_sample():
            clock[0]=600
            return final
        trial=resource.witness.PreparedTrial(outer,inner,-1)
        with patch.object(outer,"sample",side_effect=terminal_sample), patch.object(
                gate.time,"monotonic_ns",side_effect=lambda:clock[0]),patch.object(
                gate.select,"select",return_value=([99],[],[])),patch.object(
                gate,"retire_original") as retire:
            result=gate.monitor_original(child,trial,parent,baseline,
                first,selected=(0,1),cancelled=threading.Event())
        self.assertEqual(result["resource_profile"],gate.LOCAL_PROFILE)
        self.assertEqual(result["status"],"RESOURCE_ENVELOPE_OBSERVED")
        self.assertFalse(result["permission_granted"])
        child.watchdog.finish.assert_called_once()
        retire.assert_not_called()
        for wrong in (gate.HOSTED_PROFILE, gate.DEVELOPMENT_PROFILE):
            child._resource_profile=wrong
            with self.assertRaisesRegex(gate.Hold,"R13_SCOPE_JOIN"):
                gate._trial_profile(child,trial)

    def test_monitor_pressure_report_precedes_cleanup_even_when_cleanup_fails(self):
        import contextlib
        import io
        import threading
        from types import SimpleNamespace
        from unittest.mock import Mock
        import h14d_resource_witness as resource
        from first_light_diagnostics_r25 import report_child_exit

        trial = SimpleNamespace(inner=object(), outer=SimpleNamespace(expected=(1,)))
        child = SimpleNamespace(phase="RELEASE_SPENT", inner=trial.inner,
            hosted_diagnostic=True, launch_ns=1, _owner=Mock(),
            _require_watchdog=Mock())
        original = resource.Hold("HOST_PRESSURE_CHANGED")
        original.pressure_change = resource.PressureChange(
            "BETWEEN_READS", "INCREASE_LT_1MS", "UNCHANGED")
        cleanup_error = resource.Hold("R13_SCOPE_RETIREMENT_UNKNOWN")
        for cleanup_fails in (False, True):
            with self.subTest(cleanup_fails=cleanup_fails):
                def retire(*args):
                    report_child_exit(-9)
                    if cleanup_fails:
                        raise cleanup_error
                buf = io.StringIO()
                with contextlib.redirect_stderr(buf), patch.object(
                        gate, "_trial_profile", return_value=gate.LOCAL_PROFILE), patch.object(
                        resource, "validate_prefix", side_effect=original), patch.object(
                        gate, "retire_original", side_effect=retire) as cleanup:
                    with self.assertRaises(resource.Hold) as caught:
                        gate.monitor_original(child, trial, None, None, None,
                            selected=(0,), cancelled=threading.Event())
                self.assertIs(caught.exception, cleanup_error if cleanup_fails else original)
                cleanup.assert_called_once_with(child, trial)
                expected = [
                    "FIRST_LIGHT_DIAG FAIL PRIMARY_HOST_PRESSURE_CHANGED",
                    "FIRST_LIGHT_DIAG FAIL PRESSURE_BETWEEN_READS_INCREASE_LT_1MS_UNCHANGED",
                    "FIRST_LIGHT_DIAG FAIL CHILD_EXIT_UNKNOWN"]
                if cleanup_fails:
                    expected.append("FIRST_LIGHT_DIAG FAIL CLEANUP_R13_SCOPE_RETIREMENT_UNKNOWN")
                self.assertEqual(buf.getvalue().splitlines(), expected)

    def test_monitor_diagnostic_failure_still_retires(self):
        import threading
        from types import SimpleNamespace
        from unittest.mock import Mock
        import h14d_resource_witness as resource
        import first_light_diagnostics_r25 as diagnostics
        trial = SimpleNamespace(inner=object(), outer=SimpleNamespace(expected=(1,)))
        child = SimpleNamespace(phase="RELEASE_SPENT", inner=trial.inner,
            hosted_diagnostic=True, launch_ns=1, _owner=Mock(),
            _require_watchdog=Mock())
        with patch.object(gate, "_trial_profile", return_value=gate.LOCAL_PROFILE), patch.object(
                resource, "validate_prefix", side_effect=resource.Hold("HOST_PRESSURE")), patch.object(
                diagnostics, "report_primary", side_effect=RuntimeError("fixture")), patch.object(
                gate, "retire_original") as cleanup:
            with self.assertRaises(RuntimeError):
                gate.monitor_original(child, trial, None, None, None,
                    selected=(0,), cancelled=threading.Event())
        cleanup.assert_called_once_with(child, trial)

    def test_cancel_retires_direct_original_even_when_scope_kill_fails(self):
        child, mark = self.make()
        from types import SimpleNamespace
        trial = SimpleNamespace(outer=None, kill_fd=-1)
        with patch.object(gate, "_kill_original_scope",
                          side_effect=gate.Hold("fixture kill failure")):
            with self.assertRaisesRegex(gate.Hold, "fixture kill failure"):
                gate.retire_original(child, trial)
        self.assertIsNotNone(child.status)
        self.assertFalse(mark.exists())

    def test_child_closes_inherited_fd_without_affecting_parent(self):
        fd = os.open("/dev/null", os.O_RDONLY)
        self.addCleanup(os.close, fd)
        def setup():
            if fd in gate._open_fds():
                raise AssertionError("inherited descriptor")
        child = gate.GatedOriginal(setup=setup, run=lambda: None)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        with patch.object(child, "_check_placement"), patch.object(child, "_require_watchdog"):
            child.release()
        self.assertEqual(child.reap(child.final_ns), 0)
        os.fstat(fd)

    def test_unexpected_close_error_never_releases_child(self):
        fd = os.open("/dev/null", os.O_RDONLY)
        self.addCleanup(os.close, fd)
        real_close = os.close
        def close(value):
            if value == fd:
                raise OSError(5, "fixture")
            real_close(value)
        with patch.object(gate.os, "close", side_effect=close):
            child = gate.GatedOriginal(setup=lambda: None, run=lambda: None)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        self.assertEqual(child.reap(child.final_ns), 2)
        os.fstat(fd)

    def test_setup_leaked_descriptor_refuses_before_ready(self):
        child = gate.GatedOriginal(setup=lambda: os.open("/dev/null", os.O_RDONLY),
                                   run=lambda: None)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        os.write(child.gate, b"P")
        with self.assertRaisesRegex(gate.Hold, "R13_GATE_CLOSED"):
            gate._expect(child.ready, b"R", child.prefix_ns)
        self.assertEqual(child.reap(child.final_ns), 2)

    def test_release_requires_independent_watchdog(self):
        child, mark = self.make()
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        with patch.object(child, "_check_placement"):
            with self.assertRaisesRegex(gate.Hold, "R13_WATCHDOG_REQUIRED"):
                child.release()
        self.assertFalse(mark.exists())

    def test_failure_retirement_reads_original_occupancy_not_failed_reader(self):
        child, mark = self.make()
        from types import SimpleNamespace
        outer = SimpleNamespace(retirement_empty=lambda: True,
                                sample=lambda: self.fail("failed Reader reused"))
        trial = SimpleNamespace(outer=outer, kill_fd=-1)
        with patch.object(gate, "_kill_original_scope"):
            result = gate.retire_original(child, trial)
        self.assertEqual(result["status"], "EMPTY_AFTER_FAILURE")
        self.assertFalse(result["full_resource_audit"])
        self.assertFalse(mark.exists())

    def _terminal_fixture(self, *, occupied=True, stuck=False, status=0,
                          cancelled=False, stop_ns=1_000_000_000):
        # Actual Heart sample validation and pinned kill write into a benign
        # pipe (no host cgroup mutation). Clock/occupancy are deterministic.
        from dataclasses import replace
        from types import SimpleNamespace
        from unittest.mock import Mock
        import threading
        import test_h14d_resource_witness as resource
        fixture = resource.ResourceWitnessTests()
        fixture.setUp()
        clock = [450]
        prior = fixture.active
        reads = [0]
        def sample():
            reads[0] += 1
            active = occupied and (reads[0] == 1 or stuck)
            start = clock[0]+1
            clock[0] = start+10
            return replace(prior, start_ns=start, end_ns=clock[0],
                populated=int(active), levels=(fixture.ancestor,
                    replace(fixture.child, tasks=int(active))))
        outer = SimpleNamespace(expected=((1,10),(1,11)),
                                sample=sample, _check=Mock())
        inner = object()
        child = SimpleNamespace(status=status, phase="REAPED", inner=inner,
            stop_ns=stop_ns, launch_ns=200, _owner=Mock())
        token = threading.Event()
        if cancelled:
            token.set()
        read_fd, write_fd = os.pipe2(os.O_NONBLOCK | os.O_CLOEXEC)
        self.addCleanup(os.close, read_fd)
        self.addCleanup(os.close, write_fd)
        trial = SimpleNamespace(inner=inner, outer=outer, kill_fd=write_fd)
        samples = [prior]
        def advance(seconds):
            clock[0] += int(seconds*1e9)
        def complete():
            with patch.object(gate.time, "monotonic_ns", side_effect=lambda:clock[0]), patch.object(
                    gate.time, "sleep", side_effect=advance):
                gate._complete_retirement(child, trial, fixture.parent, samples,
                    selected=(0,1), cancelled=token)
        return complete, samples, read_fd, fixture, outer

    def test_clean_commit_retires_residual_scope_and_keeps_audit(self):
        complete, samples, fd, fixture, outer = self._terminal_fixture()
        complete()
        self.assertEqual(os.read(fd, 8), b"1")
        outer._check.assert_called_once()
        self.assertEqual([s.populated for s in samples], [1,1,0])
        self.assertEqual(fixture.check(samples=tuple(samples))["status"],
                         "RESOURCE_ENVELOPE_OBSERVED")

    def test_already_empty_scope_needs_no_kill(self):
        complete, samples, fd, _, outer = self._terminal_fixture(occupied=False)
        complete()
        self.assertEqual([s.populated for s in samples], [1,0])
        outer._check.assert_not_called()
        with self.assertRaises(BlockingIOError):
            os.read(fd, 8)

    def test_stuck_scope_refuses_before_original_stop(self):
        complete, samples, fd, _, outer = self._terminal_fixture(
            stuck=True, stop_ns=100_000_450)
        with self.assertRaisesRegex(gate.Hold, "^R13_DESCENDANTS_REMAIN$"):
            complete()
        self.assertEqual(os.read(fd, 8), b"1")
        outer._check.assert_called_once()
        self.assertTrue(all(s.populated == 1 for s in samples))

    def test_no_normal_retirement_on_failed_or_cancelled_payload(self):
        for kwargs, code in (({"status":2},"R13_REAP_SCOPE"),
                             ({"cancelled":True},"R13_STOP_REQUESTED")):
            complete, samples, fd, _, outer = self._terminal_fixture(**kwargs)
            with self.assertRaisesRegex(gate.Hold, code):
                complete()
            self.assertEqual(len(samples), 1)
            outer._check.assert_not_called()
            with self.assertRaises(BlockingIOError):
                os.read(fd, 8)

    def test_actual_watchdog_parent_eof_writes_and_kills_original(self):
        child, mark = self.make()
        control_r, control_w = os.pipe()
        ack_r, ack_w = os.pipe()
        kill_r, kill_w = os.pipe()
        pid = os.fork()
        if pid == 0:
            gate._watchdog_worker(control_r, ack_w, kill_w, child.pidfd,
                                  time.monotonic_ns() + 2_000_000_000)
        os.close(control_r)
        os.close(ack_w)
        os.close(kill_w)
        try:
            end = time.monotonic_ns() + 2_000_000_000
            gate._expect(ack_r, b"A", end)
            gate._expect(ack_r, b"", end)
            os.close(control_w)
            control_w = None
            gate._expect(kill_r, b"1", end)
            self.assertEqual(child.reap(child.final_ns), -9)
            self.assertEqual(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]), 1)
            pid = None
            self.assertFalse(mark.exists())
        finally:
            for fd in (control_w, ack_r, kill_r):
                if fd is not None:
                    os.close(fd)
            if pid is not None:
                try:
                    os.kill(pid, 9)
                except ProcessLookupError:
                    pass
                os.waitpid(pid, 0)

    def test_actual_watchdog_deadline_writes_without_parent_eof(self):
        child, mark = self.make()
        control_r, control_w = os.pipe()
        ack_r, ack_w = os.pipe()
        kill_r, kill_w = os.pipe()
        pid = os.fork()
        if pid == 0:
            gate._watchdog_worker(control_r, ack_w, kill_w, child.pidfd,
                                  time.monotonic_ns() + 150_000_000)
        os.close(control_r)
        os.close(ack_w)
        os.close(kill_w)
        try:
            end = time.monotonic_ns() + 2_000_000_000
            gate._expect(ack_r, b"A", end)
            gate._expect(kill_r, b"1", end)
            self.assertEqual(child.reap(child.final_ns), -9)
            self.assertEqual(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]), 1)
            pid = None
        finally:
            for fd in (control_w, ack_r, kill_r):
                os.close(fd)
            if pid is not None:
                try:
                    os.kill(pid, 9)
                except ProcessLookupError:
                    pass
                os.waitpid(pid, 0)

    def _release_benign_channel(self, child):
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        import select
        self.assertFalse(select.select([child.admission_control], [], [], 0)[0])
        with patch.object(child, "_check_placement"), patch.object(child, "_require_watchdog"):
            child.release()

    def test_actual_admission_socket_retains_original_sender_credentials(self):
        def payload(fd):
            if gate._open_fds() != {0, 1, 2, fd}:
                raise AssertionError("unexpected client descriptors")
            if os.get_inheritable(fd):
                raise AssertionError("exec inheritance")
            sock = socket.socket(fileno=fd)
            try:
                sock.settimeout(1)
                if sock.send(b"Q") != 1:
                    raise AssertionError("send")
                data, ancillary, flags, _ = sock.recvmsg(
                    1, socket.CMSG_SPACE(struct.calcsize("3i")))
                expected = [(socket.SOL_SOCKET, socket.SCM_CREDENTIALS,
                             struct.pack("3i", os.getppid(), os.getuid(), os.getgid()))]
                if data != b"X" or ancillary != expected or flags:
                    raise AssertionError("parent sender mismatch")
            finally:
                sock.close()
        child = gate.GatedOriginal(setup=lambda: None, run=payload, admission_socket=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        self.assertEqual(len(child.admission_child_fds), 1)
        self.assertFalse(os.get_inheritable(child.admission_control))
        self.assertNotEqual(child.admission_child_identity, child.admission_parent_identity)
        self._release_benign_channel(child)
        sock = socket.socket(fileno=child.admission_control)
        try:
            sock.settimeout(1)
            data, ancillary, flags, _ = sock.recvmsg(
                1, socket.CMSG_SPACE(struct.calcsize("3i")))
            self.assertEqual(data, b"Q")
            self.assertEqual(flags, 0)
            self.assertEqual(ancillary, [(socket.SOL_SOCKET, socket.SCM_CREDENTIALS,
                                          struct.pack("3i", child.pid, os.getuid(), os.getgid()))])
            self.assertEqual(sock.send(b"X"), 1)
            self.assertEqual(sock.recv(1), b"")
        finally:
            sock.detach()
        self.assertEqual(child.reap(child.final_ns), 0)
        self.assertIsNone(child.admission_control)

    def test_admission_socket_eof_does_not_progress(self):
        def payload(fd):
            with socket.socket(fileno=fd) as sock:
                sock.settimeout(1)
                sock.send(b"Q")
                if sock.recv(1) != b"X":
                    raise AssertionError("control lost")
        child = gate.GatedOriginal(setup=lambda: None, run=payload, admission_socket=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        self._release_benign_channel(child)
        sock = socket.socket(fileno=child.admission_control)
        try:
            sock.settimeout(1)
            self.assertEqual(sock.recv(1), b"Q")
        finally:
            sock.detach()
        child._close_admission()
        self.assertEqual(child.reap(child.final_ns), 2)

    def test_admission_socket_abort_retires_original_and_endpoint(self):
        child = gate.GatedOriginal(setup=lambda: None, run=lambda *fds: None,
                                   admission_socket=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        child.abort()
        self.assertIsNone(child.admission_control)
        self.assertNotEqual(child.reap(child.final_ns), 0)

    def test_admission_socket_refuses_wrong_type_or_missing_passcred(self):
        for kind in (socket.SOCK_STREAM, socket.SOCK_SEQPACKET):
            first, second = socket.socketpair(socket.AF_UNIX, kind)
            with first as sock, second:
                with self.assertRaisesRegex(gate.Hold, "R13_ADMISSION_SOCKET"):
                    gate._admission_identities((sock.fileno(),))

    def test_hosted_child_receives_original_exact_stop_deadline(self):
        def payload(fd, stop_ns):
            with socket.socket(fileno=fd) as sock:
                sock.send(struct.pack("!Q", stop_ns))
        child = gate.GatedOriginal(setup=lambda: None, run=payload,
                                   admission_socket=True, hosted_deadline=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        with patch.object(child, "_check_placement"), patch.object(child, "_require_watchdog"):
            child.release()
        sock = socket.socket(fileno=child.admission_control)
        try:
            sock.settimeout(1)
            self.assertEqual(struct.unpack("!Q", sock.recv(8))[0], child.stop_ns)
        finally:
            sock.detach()
        self.assertEqual(child.reap(child.final_ns), 0)
