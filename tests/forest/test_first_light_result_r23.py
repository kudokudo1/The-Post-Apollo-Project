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
