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
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        self.assertFalse(mark.exists())
        with patch.object(child, "_check_placement"):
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
