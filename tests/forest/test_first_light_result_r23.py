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
