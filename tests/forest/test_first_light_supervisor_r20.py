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



class LocalStartupTests(unittest.TestCase):
    def inp(self):
        return r.LocalUnitOriginal("a"*32,31001,31002,1234,9,
            10,11,12,13,14,15,16,17,reviewed_sha="b"*40,
            local_pin=r.LocalProviderPin("c"*64,6146493931))

    def test_local_startup_joins_resource_and_spirit_before_release(self):
        self._check_local_startup(r.LOCAL_PROFILE)

    def test_development_startup_keeps_same_spirit_and_release_order(self):
        self._check_local_startup(r.DEVELOPMENT_PROFILE)

    def _check_local_startup(self, expected_profile):
        from dataclasses import replace
        from first_light_supervisor_r17 import LocalOriginalAdmissionExchange, LocalAdmissionMonitor
        inp = replace(self.inp(), resource_profile=expected_profile)
        parent, trial, child = Mock(), Mock(), Mock()
        trial.outer.expected = ((1,2),)
        events = Mock()
        @contextmanager
        def retained_parent(unit, *, profile):
            self.assertEqual(unit,"forest-local-first-light-"+"a"*32+".service")
            self.assertEqual(profile,expected_profile)
            yield parent
        @contextmanager
        def retained_trial(original, *, selected, profile):
            self.assertIs(original,parent)
            self.assertEqual(profile,expected_profile)
            yield trial
        @contextmanager
        def scratch(*args):
            yield 22
        with patch.object(r.LocalUnitOriginal,"check_live"), patch.object(
                r,"_selected_cpus",return_value=(2,3)),patch.object(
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
                r,"LocalGrantPolicy",return_value=events.policy),patch.object(
                r,"retain_original_scratch",scratch),patch(
                "first_light_supervisor_r17.LocalOriginalAdmissionExchange",
                return_value=events.exchange),patch(
                "first_light_supervisor_r17.LocalAdmissionMonitor",
                return_value=events.monitor),patch.object(
                r,"monitor_original",events.observe),patch.object(
                r,"finish_local_original",events.finish),patch.object(
                r,"retire_original",events.retire):
            r.prepare_local_original(inp)
            self.assertEqual(fork.call_args.kwargs["resource_profile"],expected_profile)
            events.preflight.assert_called_once()
            self.assertEqual(events.preflight.call_args.kwargs["profile"],expected_profile)
            events.policy.verify_before_arm.assert_called_once()
            events.exchange.queue_arm.assert_called_once()
            child.release.assert_called_once()
            events.observe.assert_called_once()
            events.finish.assert_called_once()
            events.retire.assert_not_called()
        with self.assertRaisesRegex(ValueError,"R40_LOCAL_AUTHORITY_HOLD"):
            r.prepare_local_original(r.UnitOriginal("a"*32,31001,31002,1234,9,
                10,11,12,13,14,15,16,17))

    def test_local_authority_refusal_prevents_scope_creation(self):
        with patch.object(r.LocalUnitOriginal,"read_authority",
                          side_effect=ValueError("caller lost")),patch.object(
                r.select,"select",return_value=([],[],[])),patch.object(
                r,"prepare_supervisor_parent") as create:
            with self.assertRaisesRegex(ValueError,"caller lost"):
                r.prepare_local_original(self.inp())
            create.assert_not_called()


    def test_local_grant_policy_uses_independent_fedora_observers(self):
        import time
        import h14d_gated_isolation as spirit
        import first_light_local_authority as authority
        inp=self.inp()
        # No actual privileged process; exact GatedOriginal type, mocked
        # kernel reads and genuine independent observer call boundaries.
        child=object.__new__(r.GatedOriginal)
        child.owner=r.threading.current_thread()
        child.phase="SETUP_COMPLETE"
        child._resource_profile=r.LOCAL_PROFILE
        child.prefix_ns=time.monotonic_ns()+5_000_000_000
        child.stop_ns=child.prefix_ns+5_000_000_000
        record={"request_sha256":"d"*64}
        with patch.object(r.os,"geteuid",return_value=0),patch.object(
                r.select,"select",return_value=([],[],[])),patch.object(
                r,"_identity",return_value=(1,2)),patch.object(
                authority,"read_local_disposition",return_value=record) as read,patch.object(
                spirit,"verify_local_restricted_root") as root,patch.object(
                spirit,"verify_local_current_post_isolation") as post,patch.object(
                spirit,"verify_restricted_root") as hosted_root,patch.object(
                spirit,"verify_current_post_isolation") as hosted_post:
            policy=r.LocalGrantPolicy(child,inp,"fixture-device-policy")
            with self.assertRaisesRegex(ValueError,"R24_POST_POLICY"):
                policy.verify_before_post()
            root.side_effect=ValueError("fixture root refusal")
            with self.assertRaisesRegex(ValueError,"fixture root refusal"):
                policy.verify_before_arm()
            self.assertFalse(policy._arm_checked)
            root.side_effect=None
            policy.verify_before_arm()
            self.assertTrue(policy._arm_checked)
            child.phase="RELEASE_SPENT"
            policy.verify_before_post()
            post.assert_called_once_with(child,root_fd=inp.root_fd,
                host_net_fd=inp.host_net_fd,host_mount_fd=inp.host_mount_fd,
                runtime_fd=inp.runtime_fd,models_fd=inp.models_fd,
                source_fd=inp.source_fd,uid=inp.uid,gid=inp.gid,
                device_profile="fixture-device-policy")
            read.assert_called_with(inp.disposition_fd,token=inp.token,
                reviewed_sha=inp.reviewed_sha,local_pin=inp.local_pin,uid=inp.uid,
                gid=inp.gid,coordinator_pid=inp.coordinator_pid,
                coordinator_pidfd=inp.coordinator_pidfd)
            hosted_root.assert_not_called()
            hosted_post.assert_not_called()
            read.side_effect=ValueError("caller lost")
            with self.assertRaisesRegex(ValueError,"caller lost"):
                policy.verify_before_post()
            self.assertEqual(post.call_count,1)

    def test_local_monitor_refuses_wrong_policy_and_spends_exact_grant(self):
        import time
        import first_light_supervisor_r17 as s
        from first_light_authority_r24 import HostedGrantPolicy
        inp=self.inp()
        wire=object.__new__(s.LocalOriginalAdmissionExchange)
        child=SimpleNamespace(_resource_profile=r.LOCAL_PROFILE,
                              inner=Mock(),_owner=Mock())
        wire.original=child
        wire._state="ARMED"
        wire.uid,wire.gid=inp.uid,inp.gid
        wire.token=bytes.fromhex(inp.token)
        wire.digest=b"d"*32
        trial=SimpleNamespace(inner=child.inner,outer=Mock())
        fd=os.open(".",os.O_RDONLY|os.O_DIRECTORY)
        self.addCleanup(os.close,fd)
        with self.assertRaisesRegex(ValueError,"R40_LOCAL_GRANT_POLICY"):
            s.LocalAdmissionMonitor(wire,trial,runtime_fd=fd,
                grant_policy=object.__new__(HostedGrantPolicy))
        policy=object.__new__(r.LocalGrantPolicy)
        policy._arm_checked=True
        policy.original=child
        policy.inp=inp
        policy.runtime_fd=fd
        policy.disposition={"request_sha256":wire.digest.hex()}
        monitor=s.LocalAdmissionMonitor(wire,trial,runtime_fd=fd,grant_policy=policy)
        wire._state="POST_RECEIVED"
        wire._post=(b"a"*16,b"b"*16)
        wire.deadline_ns=time.monotonic_ns()+5_000_000_000
        sock=Mock()
        def send(frame):
            self.assertEqual(wire._state,"SPENT")
            self.assertEqual(s._HOSTED_FRAME.unpack(frame)[0],s._LOCAL_GRANT)
            return len(frame)
        sock.send.side_effect=send
        @contextmanager
        def channel():
            yield sock
        sample=SimpleNamespace(end_ns=time.monotonic_ns())
        provider=s.ProviderObservation(1,(1,2),3,4,time.monotonic_ns(),lambda:(3,4))
        with patch.object(policy,"verify_before_post",side_effect=ValueError("isolation lost")) as verify,patch.object(
                policy,"check_live"),patch.object(wire,"_live"),patch.object(
                wire,"_channel",channel):
            with self.assertRaisesRegex(ValueError,"isolation lost"):
                monitor._grant_original(provider,sample)
            sock.send.assert_not_called()
            verify.side_effect=None
            monitor._grant_original(provider,sample)
            self.assertEqual(wire._state,"GRANTED")
            with self.assertRaises(ValueError):
                monitor._grant_original(provider,sample)
            self.assertEqual(sock.send.call_count,1)
