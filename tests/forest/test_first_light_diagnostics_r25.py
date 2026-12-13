import contextlib
import io
import unittest
import first_light_diagnostics_r25 as d


class DiagnosticTests(unittest.TestCase):
    def test_fixed_reason_only(self):
        self.assertEqual(d.reason(ValueError("R21_STAGE_FAILED")), "R21_STAGE_FAILED")
        self.assertEqual(d.reason(ValueError("https://example.invalid/secret")), "UNEXPECTED_REFUSAL")
        self.assertEqual(d.reason(OSError(13, "private", "/host/private")), "OS_ERROR")

    def test_filter_only_fixed_lines(self):
        buf = io.StringIO()
        with contextlib.redirect_stderr(buf):
            d.report_bytes(b"FIRST_LIGHT_DIAG STAGE STAGE_BEGIN\n"
                b"FIRST_LIGHT_DIAG FAIL R21_STAGE_FAILED\n"
                b"FIRST_LIGHT_DIAG FAIL secret-path\n"
                b"foreign FIRST_LIGHT_DIAG STAGE STAGE_BEGIN\n"
                b"FIRST_LIGHT_DIAG STAGE STAGE_BEGIN extra\n")
        self.assertEqual(buf.getvalue(), "FIRST_LIGHT_DIAG STAGE STAGE_BEGIN\n"
            "FIRST_LIGHT_DIAG FAIL R21_STAGE_FAILED\n")

    def test_child_exit_has_no_text_channel(self):
        buf = io.StringIO()
        with contextlib.redirect_stderr(buf):
            d.report_child_exit(d.child_exit(ValueError("R19_MOUNT_FAILED"),payload=False))
            d.report_child_exit(d.child_exit(ValueError("secret"),payload=True))
            d.report_child_exit(-9)
        self.assertEqual(buf.getvalue(), "FIRST_LIGHT_DIAG FAIL R19_MOUNT_FAILED\n"
            "FIRST_LIGHT_DIAG FAIL CHILD_PAYLOAD_FAILED\n"
            "FIRST_LIGHT_DIAG FAIL CHILD_EXIT_UNKNOWN\n")
