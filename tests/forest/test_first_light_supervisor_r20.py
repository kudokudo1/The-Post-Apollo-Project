"""R20 fixed startup composition; no root, cgroup or provider mutation."""
import os
import unittest
from types import SimpleNamespace
from unittest.mock import patch, Mock, call
from contextlib import contextmanager

import first_light_supervisor_r20 as r


class StartupTests(unittest.TestCase):
    def test_original_argument_shape(self):
        argv = ["a"*32,"31001","31002","1234","10","11","12","13","14","15","16"]
        self.assertEqual(r._args(argv), ("a"*32,31001,31002,1234,(10,11,12,13,14,15,16)))
        for bad in (argv[:-1], argv[:4]+["10"]*7,
                    argv[:3]+["/proc"]+argv[4:], ["bad"]+argv[1:]):
            with self.assertRaises(ValueError):
                r._args(bad)

    def test_child_order_and_clean_environment(self):
        inp = SimpleNamespace(uid=31001,gid=31002)
        calls = Mock()
        with patch.object(r, "enter_payload_root", calls.root), patch.object(
                r, "drop_payload_credentials", calls.credentials), patch.dict(
                os.environ, {"SECRET_FIXTURE":"not inherited"}, clear=True):
            r._child_setup(inp, supervisor_pid=100, root_identity=(1,2))
            self.assertNotIn("SECRET_FIXTURE", os.environ)
            self.assertEqual(os.environ["TMPDIR"], str(r.SCRATCH))
        self.assertEqual(calls.mock_calls, [
            call.root(supervisor_pid=100, expected_root=(1,2)),
            call.credentials(uid=31001,gid=31002,supervisor_pid=100)])

    def test_startup_uses_original_scope_and_retires_without_release(self):
        inp = r.UnitOriginal("a"*32,31001,31002,1234,9,10,11,12,13,14,15,16)
        parent = Mock()
        trial = Mock()
        trial.outer.expected = ((1,2),)
        child = Mock()
        events = Mock()
        @contextmanager
        def retained_parent(unit):
            self.assertEqual(unit, "forest-first-light-"+"a"*32+".service")
            yield parent
        @contextmanager
        def retained_trial(original, *, selected):
            self.assertIs(original,parent)
            self.assertEqual(selected,(2,3))
            yield trial
        with patch.object(r.UnitOriginal, "check_live"), patch.object(
                r, "_selected_cpus",return_value=(2,3)),patch.object(
                r,"_identity",return_value=(1,2)),patch.object(
                r,"prepare_supervisor_parent",retained_parent),patch.object(
                r,"prepare_retained_trial",retained_trial),patch.object(
                r,"preflight_outer",events.preflight),patch.object(
                r,"GatedOriginal",return_value=child) as fork,patch.object(
                r,"OriginalWatchdog",events.watchdog),patch.object(
                r,"observe_prefix",events.prefix),patch.object(
                r,"verify_gated_isolation",events.isolation),patch.object(
                r,"verify_immutable_inputs",events.inputs),patch.object(
                r,"observe_effective_device_policy",events.devices),patch.object(
                r,"retire_original",events.retire):
            with self.assertRaisesRegex(ValueError,"R20_ROOT_AND_ORIGINAL_AUTHORITY_HOLD"):
                r.prepare_original(inp)
        child.place_and_setup.assert_called_once_with(trial.inner)
        child.release.assert_not_called()
        self.assertTrue(fork.call_args.kwargs["hosted_deadline"])
        self.assertTrue(fork.call_args.kwargs["admission_socket"])
        self.assertEqual([x[0] for x in events.mock_calls],
                         ["preflight","watchdog","prefix","isolation","inputs","devices","retire"])
        events.retire.assert_called_once_with(child,trial)
