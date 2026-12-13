"""Actual benign fork/pipe/pidfd witness; no native provider or cgroup write."""
from pathlib import Path
import os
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

    def test_actual_admission_pipes_survive_only_original_child(self):
        def payload(request, response):
            # Exercise real descriptor custody, not an admission decision.
            if gate._open_fds() != {0, 1, 2, request, response}:
                raise AssertionError("unexpected client descriptors")
            if os.get_inheritable(request) or os.get_inheritable(response):
                raise AssertionError("exec inheritance")
            os.write(request, b"Q")
            gate._expect(response, b"X", time.monotonic_ns()+1_000_000_000)
        child = gate.GatedOriginal(setup=lambda: None, run=payload, admission_pipes=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        self.assertEqual(len(child.admission_child_fds), 2)
        self.assertFalse(os.get_inheritable(child.admission_request))
        self.assertFalse(os.get_inheritable(child.admission_response))
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        import select
        self.assertFalse(select.select([child.admission_request], [], [], 0)[0])
        with patch.object(child, "_check_placement"), patch.object(child, "_require_watchdog"):
            child.release()
        gate._expect(child.admission_request, b"Q", child.stop_ns)
        os.write(child.admission_response, b"X")
        gate._expect(child.admission_request, b"", child.stop_ns)
        self.assertEqual(child.reap(child.final_ns), 0)
        self.assertIsNone(child.admission_request)
        self.assertIsNone(child.admission_response)

    def test_admission_response_eof_does_not_progress(self):
        def payload(request, response):
            os.write(request, b"Q")
            gate._expect(response, b"X", time.monotonic_ns()+1_000_000_000)
        child = gate.GatedOriginal(setup=lambda: None, run=payload, admission_pipes=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        with patch.object(child, "_check_placement"), patch.object(child, "_require_watchdog"):
            child.release()
        gate._expect(child.admission_request, b"Q", child.stop_ns)
        child._close_pipe("admission_response")
        self.assertEqual(child.reap(child.final_ns), 2)

    def test_admission_pipe_abort_retires_original_and_endpoints(self):
        child = gate.GatedOriginal(setup=lambda: None, run=lambda *fds: None,
                                   admission_pipes=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        child.abort()
        self.assertIsNone(child.admission_request)
        self.assertIsNone(child.admission_response)
        self.assertNotEqual(child.reap(child.final_ns), 0)
