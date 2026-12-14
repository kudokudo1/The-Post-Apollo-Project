"""R24 exact dispatch and grant join; no workflow, acquisition or native invocation."""
import os
import time
import unittest
from unittest.mock import patch, Mock
import first_light_authority_r24 as a
import first_light_supervisor_r17 as s
from first_light_supervisor_r20 import _args


class AuthorityTests(unittest.TestCase):
    def event(self):
        return {"repository":{"full_name":a.REPOSITORY,"private":False},
            "sender":{"login":a.OPERATOR},"ref":a.REVIEWED_BRANCH_PREFIX+"b"*40,
            "inputs":{"reviewed_sha":"b"*40,"disposition":a.DISPOSITION}}

    def test_exact_manual_disposition(self):
        options = dict(reviewed_sha="b"*40,run_id="123",actor=a.OPERATOR,
                       triggering_actor=a.OPERATOR)
        record = a.validate_dispatch(self.event(),**options)
        self.assertEqual(record["request_sha256"],a._digest())
        self.assertEqual(a.validate_dispatch(dict(self.event(),
            ref=a.reviewed_ref("b"*40)),**options),record)
        for changed in (dict(self.event(),ref="other"),
                        dict(self.event(),ref="main"),
                        dict(self.event(),ref="refs/tags/"+a.REVIEWED_BRANCH_PREFIX+"b"*40),
                        dict(self.event(),ref=a.REVIEWED_BRANCH_PREFIX+"c"*40),
                        dict(self.event(),sender={"login":"foreign"}),
                        dict(self.event(),inputs={"reviewed_sha":"b"*40})):
            with self.assertRaises(ValueError):
                a.validate_dispatch(changed,**options)
        with self.assertRaises(ValueError):
            a.validate_dispatch(self.event(),**dict(options,triggering_actor="foreign"))

    def test_snapshot_ref_is_exact(self):
        self.assertEqual(a.reviewed_ref("b"*40),
                         "refs/heads/forest/first-light-reviewed/"+"b"*40)
        for invalid in ("main", "b"*39, "B"*40, "b"*40+"/other", None):
            with self.assertRaises(ValueError):
                a.reviewed_ref(invalid)

    def test_missing_independent_observer_refuses(self):
        with patch.object(a.spirit,"verify_restricted_root",None,create=True):
            with self.assertRaisesRegex(ValueError,"R24_SPIRIT_OBSERVERS_HOLD"):
                a.require_spirit_observers()

    def test_eighth_original_handle_is_explicit_and_distinct(self):
        args = ["a"*32,"31001","31001","1234","10","11","12","13",
                "14","15","16","17"]
        self.assertEqual(_args(args)[-1],(10,11,12,13,14,15,16,17))
        with self.assertRaises(ValueError):
            _args(args[:-1]+["16"])

    def test_grant_spends_before_send_and_does_not_rearm(self):
        from contextlib import contextmanager
        from types import SimpleNamespace
        exchange = Mock()
        exchange._state = "POST_RECEIVED"
        exchange.deadline_ns = time.monotonic_ns()+1_000_000_000
        exchange.held_grant_frame.return_value = b"fixture"
        sock = Mock()
        def send(frame):
            self.assertEqual(exchange._state,"SPENT")
            return len(frame)
        sock.send.side_effect = send
        @contextmanager
        def channel():
            yield sock
        exchange._channel = channel
        monitor = object.__new__(s.HostedAdmissionMonitor)
        monitor.exchange = exchange
        monitor.grant_policy = Mock()
        provider = s.ProviderObservation(1,(1,2),3,4,time.monotonic_ns(),lambda:(3,4))
        sample = SimpleNamespace(end_ns=time.monotonic_ns())
        monitor._grant_original(provider,sample)
        self.assertEqual(exchange._state,"GRANTED")
        with self.assertRaises(ValueError):
            monitor._grant_original(provider,sample)
        self.assertEqual(sock.send.call_count,1)
