import contextlib
import io
import unittest
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/forest"))
import first_light_diagnostics_r25 as d


class DiagnosticTests(unittest.TestCase):
    def test_fixed_reason_only(self):
        self.assertEqual(d.reason(ValueError("R21_STAGE_FAILED")), "R21_STAGE_FAILED")
        self.assertEqual(d.reason(ValueError("https://example.invalid/secret")), "UNEXPECTED_REFUSAL")
        self.assertEqual(d.reason(OSError(13, "private", "/host/private")), "OS_ERROR")

    def test_resource_refusals_round_trip_without_raw_text(self):
        from cgroup_observation_i5 import CgroupRefusal
        buf = io.StringIO()
        with contextlib.redirect_stderr(buf):
            for code in d._RESOURCE_CODES:
                self.assertEqual(d.reason(CgroupRefusal(code)), code)
                d.report_bytes(("FIRST_LIGHT_DIAG FAIL " + code + "\n").encode("ascii"))
            for code in ("RESOURCE_PARENT_READY", "RESOURCE_TRIAL_READY",
                         "RESOURCE_BASELINE_SAMPLED", "RESOURCE_PREFLIGHT_VERIFIED"):
                d.report_bytes(("FIRST_LIGHT_DIAG STAGE " + code + "\n").encode("ascii"))
            d.report_bytes(b"FIRST_LIGHT_DIAG FAIL HOST_PRESSURE private\n")
        self.assertEqual(buf.getvalue().splitlines(),
            ["FIRST_LIGHT_DIAG FAIL " + code for code in d._RESOURCE_CODES] +
            ["FIRST_LIGHT_DIAG STAGE " + code for code in (
                "RESOURCE_PARENT_READY", "RESOURCE_TRIAL_READY",
                "RESOURCE_BASELINE_SAMPLED", "RESOURCE_PREFLIGHT_VERIFIED")])
        self.assertEqual(d.reason(CgroupRefusal("HOST_PRESSURE private")), "UNEXPECTED_REFUSAL")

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

    def test_response_codes_round_trip_without_raw_text(self):
        from first_light_trial_host import _NATIVE_TRANSPORT_CODES
        self.assertTrue({"R14_" + x for x in _NATIVE_TRANSPORT_CODES}
                        <= set(d._RESPONSE_CODES))
        self.assertEqual(len(d._CHILD), len(set(d._CHILD)))
        self.assertLess(10 + len(d._CHILD), 256)
        buf = io.StringIO()
        with contextlib.redirect_stderr(buf):
            for code in d._RESPONSE_CODES:
                d.report_child_exit(d.child_exit(ValueError(code), payload=True))
        self.assertEqual(buf.getvalue().splitlines(),
                         ["FIRST_LIGHT_DIAG FAIL " + c for c in d._RESPONSE_CODES])

    def test_primary_pressure_context_roundtrip_and_cleanup_separation(self):
        from h14d_resource_witness import Hold, PressureChange
        error = Hold("HOST_PRESSURE_CHANGED")
        error.pressure_change = PressureChange("BETWEEN_READS",
            "INCREASE_LT_1MS", "INCREASE_GE_100MS")
        source, forwarded = io.StringIO(), io.StringIO()
        with contextlib.redirect_stderr(source):
            d.report_primary(error)
            d.report_cleanup(Hold("R13_SCOPE_RETIREMENT_UNKNOWN"))
        expected = ("FIRST_LIGHT_DIAG FAIL PRIMARY_HOST_PRESSURE_CHANGED\n"
            "FIRST_LIGHT_DIAG FAIL PRESSURE_BETWEEN_READS_INCREASE_LT_1MS_INCREASE_GE_100MS\n"
            "FIRST_LIGHT_DIAG FAIL CLEANUP_R13_SCOPE_RETIREMENT_UNKNOWN\n")
        self.assertEqual(source.getvalue(), expected)
        with contextlib.redirect_stderr(forwarded):
            d.report_bytes((source.getvalue() +
                "FIRST_LIGHT_DIAG FAIL PRESSURE_BETWEEN_READS_UNCHANGED_UNCHANGED\n"
                "FIRST_LIGHT_DIAG FAIL PRESSURE_BETWEEN_READS_PRIVATE_UNCHANGED\n"
                "FIRST_LIGHT_DIAG FAIL PRIMARY_/private\n").encode("ascii"))
        self.assertEqual(forwarded.getvalue(), expected)
        self.assertEqual(d.reason(ValueError("PRIMARY_HOST_PRESSURE_CHANGED")),
                         "UNEXPECTED_REFUSAL")

    def test_pressure_evidence_requires_exact_type_and_matching_reason(self):
        from h14d_resource_witness import Hold, PressureChange
        from types import SimpleNamespace
        buf = io.StringIO()
        with contextlib.redirect_stderr(buf):
            for exc, evidence in (
                (Hold("HOST_PRESSURE_CHANGED"), SimpleNamespace(
                    comparison="BETWEEN_READS", some="ROLLBACK", full="UNCHANGED")),
                (Hold("HOST_PRESSURE_CHANGED"), PressureChange(
                    "WITHIN_READ", "ROLLBACK", "UNCHANGED")),
                (Hold("HOST_PRESSURE_CHANGED"), PressureChange(
                    "BETWEEN_READS", "/private", "UNCHANGED")),
                (ValueError("HOST_PRESSURE_CHANGED"), PressureChange(
                    "BETWEEN_READS", "ROLLBACK", "UNCHANGED")),
            ):
                exc.pressure_change = evidence
                d.report_pressure(exc)
        self.assertEqual(buf.getvalue(), "")

    def test_ancestor_context_is_bounded_and_relayed(self):
        from h14d_resource_witness import Hold, AncestorChange
        from types import SimpleNamespace
        source, forwarded = io.StringIO(), io.StringIO()
        error = Hold("ANCESTOR_CHANGED")
        error.ancestor_change = AncestorChange("DEDICATED_UNIT","EVENT_MAX")
        with contextlib.redirect_stderr(source):
            d.report_primary(error)
            for evidence in (AncestorChange("SHARED_SLICE","/private"),
                             AncestorChange("private","EVENT_LOW"),
                             SimpleNamespace(scope="SHARED_SLICE",field="EVENT_LOW")):
                error.ancestor_change = evidence
                d.report_ancestor(error)
        expected = ["FIRST_LIGHT_DIAG FAIL PRIMARY_ANCESTOR_CHANGED",
                    "FIRST_LIGHT_DIAG FAIL ANCESTOR_DEDICATED_UNIT_EVENT_MAX"]
        self.assertEqual(source.getvalue().splitlines(),expected)
        with contextlib.redirect_stderr(forwarded):
            d.report_bytes((source.getvalue() +
                "FIRST_LIGHT_DIAG FAIL ANCESTOR_SHARED_SLICE_private\n").encode("ascii"))
        self.assertEqual(forwarded.getvalue().splitlines(),expected)
        self.assertEqual(d.reason(ValueError("ANCESTOR_DEDICATED_UNIT_EVENT_MAX")),
                         "UNEXPECTED_REFUSAL")
