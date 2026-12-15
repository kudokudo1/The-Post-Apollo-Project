"""Original result custody fixtures; no inference or privileged launch."""
import fcntl
import os
import unittest
from unittest.mock import patch
import first_light_result_r23 as r


class ResultTests(unittest.TestCase):
    @staticmethod
    def value():
        return {"token":"a"*32, "operation":"first-light-"+"b"*32,
            "attempt":"a_"+"c"*32, "session":"s_"+"d"*32,
            "reply_turn":"t_"+"e"*32, "revision":2,
            "history_sha256":r._history("READY"), "reply":"READY"}

    def test_exact_fixed_history_and_original_identity(self):
        value = self.value()
        self.assertEqual(r._decode(r._encode(value), "a"*32), value)
        for changed in (dict(value, reply="changed"), dict(value, revision=3),
                        dict(value, token="f"*32), dict(value, attempt="wrong")):
            with self.assertRaises(ValueError):
                r._decode(r._encode(changed), "a"*32)
        with self.assertRaises(ValueError):
            r._decode(b'{"token":"a","token":"b"}', "a"*32)

    def test_actual_memfd_seal_is_irreversible(self):
        # Exercise real kernel seals with fixture owner (CI is nonroot).
        fd = os.memfd_create("forest-first-light-result",
                             os.MFD_CLOEXEC | os.MFD_ALLOW_SEALING)
        try:
            os.fchmod(fd, 0o600)
            # Only the root owner predicate is mocked; actual kernel seals
            # and bytes are exercised below.
            def fixture_verify(handle, *, fresh):
                info = os.fstat(handle)
                self.assertEqual(info.st_size == 0, fresh)
                self.assertEqual(fcntl.fcntl(handle,fcntl.F_GET_SEALS),
                                 0 if fresh else r._SEALS)
            with patch.object(r, "verify_result_fd", fixture_verify):
                r.seal_result(fd, self.value())
                self.assertEqual(r.read_sealed_result(fd, token="a"*32),self.value())
            with self.assertRaises(PermissionError):
                os.pwrite(fd,b"x",0)
            with self.assertRaises(PermissionError):
                os.ftruncate(fd,0)
        finally:
            os.close(fd)

    def test_retired_payload_requires_original_grant_and_matching_attempt(self):
        import tempfile
        from pathlib import Path
        from types import SimpleNamespace
        from unittest.mock import Mock
        from first_light_supervisor_r17 import OriginalAdmissionExchange
        value = self.value()
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            record = root / r.NAME
            record.write_bytes(r._encode(value))
            record.chmod(0o600)
            scratch = os.open(root, os.O_RDONLY | os.O_DIRECTORY)
            try:
                # Synthetic lifecycle/authority only. The actual directory
                # and file checks operate on a real disposable filesystem.
                inner = object()
                outer = Mock()
                outer.retirement_empty.return_value = True
                trial = r.PreparedTrial(outer, inner, -1)
                exchange = object.__new__(OriginalAdmissionExchange)
                exchange.original = SimpleNamespace(status=0, phase="REAPED",
                    inner=inner, _owner=lambda: None)
                exchange.uid, exchange.gid = os.getuid(), os.getgid()
                exchange.token = bytes.fromhex("a"*32)
                exchange._post = (bytes.fromhex("b"*32), bytes.fromhex("c"*32))
                exchange._state = "GRANTED"
                audit = {"status":"RESOURCE_ENVELOPE_OBSERVED",
                         "accounting_scope":"RETAINED_OUTER"}
                with patch.object(r.os, "geteuid", return_value=0):
                    self.assertEqual(r.read_retired_payload(exchange,trial,scratch,audit),value)
                    exchange._state = "POST_RECEIVED"
                    with self.assertRaisesRegex(ValueError,"R23_RETIREMENT_HOLD"):
                        r.read_retired_payload(exchange,trial,scratch,audit)
                    exchange._state = "GRANTED"
                    exchange._post = (bytes.fromhex("b"*32), bytes.fromhex("f"*32))
                    with self.assertRaisesRegex(ValueError,"R23_RESULT_ORIGINAL"):
                        r.read_retired_payload(exchange,trial,scratch,audit)
                    exchange._post = (bytes.fromhex("b"*32), bytes.fromhex("c"*32))
                    record.unlink()
                    record.symlink_to("/dev/null")
                    with self.assertRaises(OSError):
                        r.read_retired_payload(exchange,trial,scratch,audit)
            finally:
                os.close(scratch)



class LocalResultTests(unittest.TestCase):
    def setUp(self):
        self.pin = r.LocalProviderPin("f"*64, 6146493931)
        self.value = dict(ResultTests.value(), **r._local_fields(self.pin))

    def test_exact_local_binding_and_cross_profile_refusal(self):
        raw = r._encode(self.value)
        self.assertEqual(r._decode(raw,"a"*32,local_pin=self.pin),self.value)
        with self.assertRaisesRegex(ValueError,"R23_RESULT_BINDING"):
            r._decode(raw,"a"*32)
        with self.assertRaisesRegex(ValueError,"R23_RESULT_BINDING"):
            r._decode(r._encode(ResultTests.value()),"a"*32,local_pin=self.pin)
        for change in (dict(model="granite3.3:2b"), dict(manifest_sha256="e"*64),
                       dict(model_size=self.pin.model_size+1), dict(request_sha256="0"*64)):
            with self.assertRaisesRegex(ValueError,"R23_RESULT_BINDING"):
                r._decode(r._encode(dict(self.value,**change)),"a"*32,local_pin=self.pin)

    def test_local_child_records_only_after_original_provider_result(self):
        import tempfile
        import time
        from pathlib import Path
        from first_light_trial_host import (TaskContext, SessionContextRef, OperationRef)
        nonce = "b"*32
        context = TaskContext("fixture-owner", "fixture-tree", None,
            "task-"+nonce, "execution-"+nonce, 1, "INTERACTIVE")
        operation = OperationRef(SessionContextRef(context,"s_"+"d"*32,1,
            "t_"+"f"*32), "first-light-"+nonce)
        commit = r.LocalCommitReference(operation,"a_"+"c"*32,
            "t_"+"e"*32,2,r._history("READY"))
        deadline = time.monotonic_ns()+5_000_000_000
        with tempfile.TemporaryDirectory() as tmp:
            scratch=Path(tmp)
            with patch.object(r,"SCRATCH",scratch), patch.object(
                    r,"run_local_public_turn",return_value=("READY",commit)) as run:
                r.run_local_and_record(deadline_ns=deadline,control_fd=99,
                    original_token="a"*32,local_pin=self.pin)
                run.assert_called_once_with(deadline_ns=deadline,control_fd=99,
                    original_token="a"*32,local_pin=self.pin)
                record=scratch/r.NAME
                self.assertEqual(record.stat().st_mode & 0o777,0o600)
                self.assertEqual(r._decode(record.read_bytes(),"a"*32,
                    local_pin=self.pin),self.value)
                with self.assertRaises(FileExistsError):
                    r.run_local_and_record(deadline_ns=deadline,control_fd=99,
                        original_token="a"*32,local_pin=self.pin)
                record.unlink()
                run.side_effect=ValueError("fixture refusal")
                with self.assertRaisesRegex(ValueError,"fixture refusal"):
                    r.run_local_and_record(deadline_ns=deadline,control_fd=99,
                        original_token="a"*32,local_pin=self.pin)
                self.assertFalse(record.exists())

    def test_local_memfd_actual_seals_and_profile_names(self):
        # Use actual memfd ownership checks with the current fixture UID as
        # the trusted root identity; not an approved supervisor.
        uid = os.geteuid()
        real_fstat = os.fstat
        from types import SimpleNamespace
        def root_fstat(fd):
            st=real_fstat(fd)
            self.assertEqual(st.st_uid,uid)
            return SimpleNamespace(st_uid=0,st_mode=st.st_mode,
                                   st_nlink=st.st_nlink,st_size=st.st_size)
        with patch.object(r.os,"geteuid",return_value=0), patch.object(
                r.os,"fstat",side_effect=root_fstat):
            fd=r.new_local_result_fd()
            other=r.new_result_fd()
            try:
                with self.assertRaisesRegex(ValueError,"R23_RESULT_HANDLE"):
                    r.verify_result_fd(fd,fresh=True)
                with self.assertRaisesRegex(ValueError,"R23_RESULT_HANDLE"):
                    r.seal_local_result(other,self.value,local_pin=self.pin)
                r.seal_local_result(fd,self.value,local_pin=self.pin)
                self.assertEqual(r.read_local_sealed_result(fd,token="a"*32,
                    local_pin=self.pin),self.value)
                with self.assertRaisesRegex(ValueError,"R23_RESULT_HANDLE"):
                    r.read_sealed_result(fd,token="a"*32)
                with self.assertRaisesRegex(ValueError,"R23_RESULT_BINDING"):
                    r.read_local_sealed_result(fd,token="a"*32,
                        local_pin=r.LocalProviderPin("e"*64,self.pin.model_size))
                with self.assertRaises(PermissionError):
                    os.pwrite(fd,b"x",0)
            finally:
                os.close(fd)
                os.close(other)

    def test_local_retirement_and_original_binding(self):
        import tempfile
        from pathlib import Path
        from types import SimpleNamespace
        from unittest.mock import Mock
        from first_light_supervisor_r17 import LocalOriginalAdmissionExchange
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            record=root/r.NAME
            record.write_bytes(r._encode(self.value))
            record.chmod(0o600)
            scratch=os.open(root,os.O_RDONLY|os.O_DIRECTORY)
            try:
                inner=SimpleNamespace(profile=r.LOCAL_PROFILE)
                outer=Mock(profile=r.LOCAL_PROFILE)
                outer.retirement_empty.return_value=True
                trial=r.PreparedTrial(outer,inner,-1)
                exchange=object.__new__(LocalOriginalAdmissionExchange)
                exchange.original=SimpleNamespace(status=0,phase="REAPED",
                    inner=inner,_owner=lambda:None,_resource_profile=r.LOCAL_PROFILE)
                exchange.uid,exchange.gid=os.getuid(),os.getgid()
                exchange.token=bytes.fromhex("a"*32)
                exchange.digest=bytes.fromhex(self.value["request_sha256"])
                exchange._post=(bytes.fromhex("b"*32),bytes.fromhex("c"*32))
                exchange._state="GRANTED"
                audit={"status":"RESOURCE_ENVELOPE_OBSERVED","accounting_scope":"RETAINED_OUTER",
                       "resource_profile":r.LOCAL_PROFILE}
                with patch.object(r.os,"geteuid",return_value=0):
                    self.assertEqual(r.read_local_retired_payload(exchange,trial,
                        scratch,audit,local_pin=self.pin),self.value)
                    dev=dict(audit,resource_profile=r.DEVELOPMENT_PROFILE,heart_pressure_qualified=False)
                    exchange.original._resource_profile=r.DEVELOPMENT_PROFILE
                    inner.profile=outer.profile=r.DEVELOPMENT_PROFILE
                    self.assertEqual(r.read_local_retired_payload(exchange,trial,scratch,dev,
                        local_pin=self.pin,resource_profile=r.DEVELOPMENT_PROFILE),self.value)
                    with self.assertRaisesRegex(ValueError,"R23_RETIREMENT_HOLD"):
                        r.read_local_retired_payload(exchange,trial,scratch,dev,local_pin=self.pin)
                    with self.assertRaisesRegex(ValueError,"R23_RETIREMENT_HOLD"):
                        r.read_local_retired_payload(exchange,trial,scratch,audit,local_pin=self.pin,
                            resource_profile=r.DEVELOPMENT_PROFILE)
                    exchange.original._resource_profile=r.LOCAL_PROFILE
                    inner.profile=outer.profile=r.LOCAL_PROFILE
                    for wrong_audit in (dict(audit,resource_profile="HOSTED_FIXED_PUBLIC"),
                                        {k:v for k,v in audit.items() if k!="resource_profile"}):
                        with self.assertRaisesRegex(ValueError,"R23_RETIREMENT_HOLD"):
                            r.read_local_retired_payload(exchange,trial,scratch,wrong_audit,
                                                        local_pin=self.pin)
                    with self.assertRaisesRegex(ValueError,"R23_RETIREMENT_HOLD"):
                        r.read_retired_payload(exchange,trial,scratch,audit)
                    for state,empty in (("POST_RECEIVED",True),("GRANTED",False)):
                        exchange._state=state
                        outer.retirement_empty.return_value=empty
                        with self.assertRaisesRegex(ValueError,"R23_RETIREMENT_HOLD"):
                            r.read_local_retired_payload(exchange,trial,scratch,audit,local_pin=self.pin)
                    exchange._state="GRANTED"
                    outer.retirement_empty.return_value=True
                    exchange._post=(bytes.fromhex("b"*32),bytes.fromhex("d"*32))
                    with self.assertRaisesRegex(ValueError,"R23_RESULT_ORIGINAL"):
                        r.read_local_retired_payload(exchange,trial,scratch,audit,local_pin=self.pin)
            finally:
                os.close(scratch)
