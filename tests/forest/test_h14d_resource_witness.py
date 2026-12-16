"""Offline H14-D Heart resource tests; no Docker/kernel/host calls."""
from dataclasses import replace
import unittest
from unittest.mock import patch, call
from h14d_resource_witness import (
    CAP, GIB, QUOTA, MIN_HOST_MIB, Hold, Level, Sample, Reader, evaluate, preflight, preflight_outer, validate_prefix,
)


import h14d_resource_witness as witness


class ResourceWitnessTests(unittest.TestCase):
    def setUp(self):
        self.ancestor = Level((1, 10), GIB, "unlimited", "unlimited",
                              (None, 100000), ((0, 3),), 12,
                              "unlimited", (0,) * 6)
        self.child = Level((1, 11), 16*1024**2, CAP, "unlimited",
                           QUOTA, ((0, 1),), 2, 128, (0,) * 6)
        self.psi = ((0, 0, 0, 10), (0, 0, 0, 5))
        self.parent = Sample(1, 100, (self.ancestor,), 12000,
                             self.psi, None, None, None, None, None)
        self.active = Sample(300, 400, (self.ancestor, self.child),
                             12000, self.psi, 32*1024**2, 0, 0, 100, 1)
        self.final = replace(self.active, start_ns=500, end_ns=600,
                             levels=(self.ancestor, replace(self.child, tasks=0)),
                             cpu_usec=200, populated=0)

    def check(self, parent=None, samples=None, selected=(0, 1), launch_ns=200, expected_leaf=(1, 11)):
        return evaluate(self.parent if parent is None else parent,
                        (self.active, self.final) if samples is None else samples,
                        selected=selected, launch_ns=launch_ns, expected_leaf=expected_leaf)

    def changed(self, **fields):
        return replace(self.active, levels=(self.ancestor, replace(self.child, **fields)))

    def test_exact_reference_no_authority(self):
        r = self.check()
        self.assertEqual(r["status"], "RESOURCE_ENVELOPE_OBSERVED")
        self.assertEqual(r["samples"], 2)
        self.assertEqual(r["kernel_peak_reported_bytes"], 32*1024**2)
        self.assertEqual(r["cpu_usage_usec_observed_delta"], 100)
        self.assertEqual(r["safe_actions"], [])
        for k in ("terminal_verified", "device_isolation_verified",
                  "measurement_coverage_complete", "resource_requirements_established",
                  "resource_reserved", "safe_to_start_inference", "permission_granted",
                  "production_authority"):
            self.assertIs(r[k], False)

    def test_parent_headroom_age_and_cpu(self):
        for bad in (
            replace(self.parent, host_available_mib=10239),
            replace(self.parent, levels=(replace(self.ancestor, hard=10*GIB),)),
            replace(self.parent, levels=(replace(self.ancestor, high=10*GIB),)),
            replace(self.parent, levels=(replace(self.ancestor, quota=(199999, 100000)),)),
            replace(self.parent, levels=(replace(self.ancestor, pids_max=139),)),
            replace(self.parent, levels=(replace(self.ancestor, cpus=((0, 2),)),)),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.check(parent=bad)
        with self.assertRaises(Hold):
            preflight(self.parent, selected=(0, 1), now_ns=1_000_000_101)
        for bad in ((0, 0), (False, 1), (0, 4), (1, 0)):
            with self.subTest(selected=bad), self.assertRaises(Hold):
                self.check(selected=bad)

    def test_child_limits_and_accounting(self):
        for bad in (
            self.changed(hard=CAP+1), self.changed(quota=(200001, 100000)),
            self.changed(cpus=((0, 2),)), self.changed(pids_max=129),
            self.changed(high=CAP-1), self.changed(events=(0, 0, 1, 0, 0, 0)),
            replace(self.active, swap=1), replace(self.active, swap_max=1),
            replace(self.active, peak=CAP+1), replace(self.active, peak=0),
            replace(self.active, host_available_mib=4096),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.check(samples=(bad, self.final))

    def test_identity_and_ancestor_changes(self):
        for bad in (
            replace(self.final, levels=(self.ancestor, replace(self.child, identity=(1, 12), tasks=0))),
            replace(self.final, levels=(replace(self.ancestor, identity=(1, 20)), self.final.levels[-1])),
            replace(self.final, levels=(replace(self.ancestor, hard=20*GIB), self.final.levels[-1])),
            replace(self.final, levels=(replace(self.ancestor, events=(0, 1, 0, 0, 0, 0)), self.final.levels[-1])),
            replace(self.final, levels=(self.final.levels[-1],)),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.check(samples=(self.active, bad))

    def test_independent_leaf_identity_not_first_sample(self):
        with self.assertRaises(Hold):
            self.check(expected_leaf=(1, 12))
        with self.assertRaises(Hold):
            self.check(expected_leaf=(1, 10))

    def test_stall_gap_and_counter_regression(self):
        for bad in (
            replace(self.final, host_pressure=((0, 0, 0, 11), self.psi[1])),
            replace(self.final, host_pressure=((1, 0, 0, 10), self.psi[1])),
            replace(self.final, start_ns=1_000_000_401, end_ns=1_000_000_500),
            replace(self.final, start_ns=399),
            replace(self.final, cpu_usec=99),
            replace(self.final, peak=self.active.peak-1),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.check(samples=(self.active, bad))

    def test_quiescence_required_not_terminal_authority(self):
        for bad in (
            replace(self.final, populated=1),
            replace(self.final, levels=(self.ancestor, self.child)),
            replace(self.final, populated=None),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.check(samples=(self.active, bad))
        with self.assertRaises(Hold):
            self.check(samples=(self.active,))
        self.assertFalse(self.check()["terminal_verified"])

    def test_invalid_types_do_not_coerce(self):
        for bad in (
            replace(self.active, swap=False),
            replace(self.active, levels=(self.ancestor, replace(self.child, tasks=True))),
            replace(self.active, host_available_mib=True),
            replace(self.active, levels=(self.ancestor, replace(self.child, cpus=((0, 0), (1, 1))))),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.check(samples=(bad, self.final))


    def outer_baseline(self):
        # Empty does not mean uncharged; preserve observed nonzero peak.
        return replace(self.active, start_ns=110, end_ns=150,
                       levels=(self.ancestor, replace(self.child, tasks=0,
                               current=4*1024**2)),
                       peak=8*1024**2, cpu_usec=10, populated=0)

    def outer_check(self, baseline, samples=None, **kw):
        return evaluate(self.parent,
                        (self.active, self.final) if samples is None else samples,
                        selected=(0, 1), launch_ns=200, expected_leaf=(1, 11),
                        scope="RETAINED_OUTER", baseline=baseline, **kw)

    def test_retained_outer_observed_baseline_not_reset(self):
        baseline = self.outer_baseline()
        self.assertEqual(preflight_outer(self.parent, baseline, selected=(0, 1),
                         now_ns=200, expected_leaf=(1, 11)),
                         "OUTER_RESOURCE_PREFLIGHT_REFERENCE")
        r = self.outer_check(baseline)
        self.assertEqual(r["accounting_scope"], "RETAINED_OUTER")
        self.assertTrue(r["outer_baseline_observed"])
        self.assertEqual(r["outer_baseline_current_bytes"], 4*1024**2)
        self.assertEqual(r["outer_baseline_peak_bytes"], 8*1024**2)
        self.assertEqual(r["cpu_usage_usec_observed_delta"], 190)
        self.assertFalse(r["terminal_verified"])
        self.assertFalse(r["permission_granted"])
        self.assertFalse(r["measurement_coverage_complete"])
        self.assertEqual(r["safe_actions"], [])

    def test_retained_calibration_observation(self):
        baseline = self.outer_baseline()
        result = self.outer_check(baseline)
        c = result["calibration_observation"]
        self.assertEqual(c["baseline_charge_bytes"], 4*1024**2)
        self.assertEqual(c["sampled_peak_charge_bytes"], 16*1024**2)
        self.assertEqual(c["sampled_incremental_charge_bytes"], 12*1024**2)
        self.assertEqual(c["kernel_peak_minus_baseline_charge_bytes"], 28*1024**2)
        self.assertTrue(c["kernel_peak_advanced"])
        self.assertEqual(c["cpu_usage_usec_delta"], 190)
        self.assertEqual(c["cpu_counter_interval_min_ns"], 350)
        self.assertEqual(c["cpu_counter_interval_max_ns"], 490)
        self.assertEqual(c["average_cpu_millicores_lower"], 190000000//490)
        self.assertEqual(c["average_cpu_millicores_upper"], (190000000+349)//350)
        self.assertEqual(c["max_active_sample_gap_ns"], 100)
        self.assertEqual(c["max_sample_duration_ns"], 100)
        self.assertEqual(c["first_active_start_after_baseline_ns"], 150)
        for key in ("model_only_measurement", "measurement_coverage_complete",
                    "requirements_established", "source_authenticated", "permission_granted"):
            self.assertIs(c[key], False)
        self.assertNotIn("calibration_observation", self.check())

    def test_retained_calibration_does_not_count_inherited_peak_as_new(self):
        baseline = replace(self.outer_baseline(), peak=self.active.peak)
        c = self.outer_check(baseline)["calibration_observation"]
        self.assertFalse(c["kernel_peak_advanced"])
        self.assertIsNone(c["kernel_peak_minus_baseline_charge_bytes"])
        self.assertEqual(c["sampled_incremental_charge_bytes"], 12*1024**2)

    def test_scope_selection_no_fallback(self):
        baseline = self.outer_baseline()
        self.assertEqual(self.check()["accounting_scope"], "DIRECT")
        self.assertFalse(self.check()["outer_baseline_observed"])
        for scope, b in (("DIRECT", baseline), ("RETAINED_OUTER", None),
                         ("AUTO", baseline), (False, None)):
            with self.subTest(scope=scope), self.assertRaises(Hold):
                evaluate(self.parent, (self.active, self.final), selected=(0, 1),
                         launch_ns=200, expected_leaf=(1, 11), scope=scope, baseline=b)

    def test_baseline_empty_exact_and_fresh(self):
        b = self.outer_baseline()
        for bad in (
            replace(b, populated=1),
            replace(b, levels=(self.ancestor, replace(b.levels[-1], tasks=1))),
            replace(b, levels=(self.ancestor, replace(b.levels[-1], identity=(1, 12)))),
            replace(b, levels=(replace(self.ancestor, identity=(1, 20)), b.levels[-1])),
            replace(b, levels=(self.ancestor, replace(b.levels[-1], hard=CAP+1))),
            replace(b, levels=(self.ancestor, replace(b.levels[-1], events=(1,0,0,0,0,0)))),
            replace(b, swap=1), replace(b, swap_max=1), replace(b, peak=0),
            replace(b, host_available_mib=4096),
            replace(b, host_pressure=((0,0,0,11), self.psi[1])),
            replace(b, start_ns=201, end_ns=202),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                self.outer_check(bad)
        fresh_parent = replace(self.parent, start_ns=1_000_000_100, end_ns=1_000_000_200)
        with self.assertRaisesRegex(Hold, "BASELINE_STALE"):
            preflight_outer(fresh_parent, b, selected=(0,1),
                            now_ns=1_000_000_201, expected_leaf=(1,11))

    def test_first_observation_completion_boundary_both_scopes(self):
        # First start can be on time while the completed observation is late.
        boundary = 200 + 1_000_000_000
        first = replace(self.active, start_ns=boundary-100, end_ns=boundary)
        final = replace(self.final, start_ns=boundary+100, end_ns=boundary+200)
        for scope, baseline in (("DIRECT", None),
                                ("RETAINED_OUTER", self.outer_baseline())):
            with self.subTest(scope=scope):
                args = dict(selected=(0,1), launch_ns=200,
                            expected_leaf=(1,11), scope=scope, baseline=baseline)
                self.assertEqual(evaluate(self.parent, (first, final), **args)["status"],
                                 "RESOURCE_ENVELOPE_OBSERVED")
                late = replace(first, end_ns=boundary+1)
                with self.assertRaisesRegex(Hold, "FIRST_OBSERVATION_LATE"):
                    evaluate(self.parent, (late, final), **args)

    def test_baseline_counter_continuity_and_first_active(self):
        b = self.outer_baseline()
        for active in (
            replace(self.active, peak=b.peak-1),
            replace(self.active, cpu_usec=b.cpu_usec-1),
            replace(self.active, levels=(self.ancestor, replace(self.child, high=CAP))),
            replace(self.active, start_ns=1_000_000_201, end_ns=1_000_000_202),
            replace(self.active, populated=0),
        ):
            with self.subTest(active=active), self.assertRaises(Hold):
                self.outer_check(b, (active,self.final))
        with self.assertRaises(Hold):
            self.outer_check(b, (self.active,replace(self.final,populated=1)))


    def test_shared_prefix_active_only_no_authority(self):
        for scope, baseline in (("DIRECT", None),
                                ("RETAINED_OUTER", self.outer_baseline())):
            with self.subTest(scope=scope):
                args = dict(selected=(0, 1), launch_ns=200, expected_leaf=(1, 11),
                            scope=scope, baseline=baseline)
                result = validate_prefix(self.parent, self.active, **args)
                self.assertEqual(result.pop("status"), "RESOURCE_PREFIX_REFERENCE")
                self.assertEqual(result.pop("accounting_scope"), scope)
                self.assertEqual(result.pop("safe_actions"), [])
                self.assertTrue(all(value is False for value in result.values()))
                with self.assertRaises(Hold):
                    evaluate(self.parent, (self.active,), **args)

    def test_prefix_and_final_refuse_same_invalid_first(self):
        baseline = self.outer_baseline()
        for scope, b in (("DIRECT", None), ("RETAINED_OUTER", baseline)):
            args = dict(selected=(0, 1), launch_ns=200, expected_leaf=(1, 11),
                        scope=scope, baseline=b)
            for first in (
                self.changed(hard=CAP+1),
                self.changed(identity=(1, 12)),
                self.changed(tasks=0),
                replace(self.active, populated=0),
                replace(self.active, swap=1),
                replace(self.active, host_available_mib=4096),
                replace(self.active, host_pressure=((0,0,0,11), self.psi[1])),
                replace(self.active, start_ns=199),
                replace(self.active, start_ns=1_000_000_100, end_ns=1_000_000_201),
            ):
                with self.subTest(scope=scope, first=first):
                    with self.assertRaises(Hold) as prefix_error:
                        validate_prefix(self.parent, first, **args)
                    with self.assertRaises(Hold) as final_error:
                        evaluate(self.parent, (first, self.final), **args)
                    self.assertEqual(str(prefix_error.exception), str(final_error.exception))

    def test_prefix_retained_baseline_continuity_and_no_fallback(self):
        b = self.outer_baseline()
        args = dict(selected=(0, 1), launch_ns=200, expected_leaf=(1, 11),
                    scope="RETAINED_OUTER")
        for baseline in (None, replace(b, populated=1),
                         replace(b, levels=(self.ancestor,
                                            replace(b.levels[-1], identity=(1,12)))),
                         replace(b, cpu_usec=self.active.cpu_usec+1),
                         replace(b, peak=self.active.peak+1)):
            with self.subTest(baseline=baseline), self.assertRaises(Hold):
                validate_prefix(self.parent, self.active, baseline=baseline, **args)
        for scope, baseline in (("DIRECT", b), ("AUTO", b)):
            with self.subTest(scope=scope), self.assertRaises(Hold):
                validate_prefix(self.parent, self.active, selected=(0, 1),
                                launch_ns=200, expected_leaf=(1, 11),
                                scope=scope, baseline=baseline)

    def test_final_calls_shared_prefix_with_original_sample_objects(self):
        b = self.outer_baseline()
        with patch("h14d_resource_witness.validate_prefix",
                   wraps=validate_prefix) as shared:
            self.outer_check(b)
            shared.assert_called_once()
            self.assertIs(shared.call_args.args[0], self.parent)
            self.assertIs(shared.call_args.args[1], self.active)
            self.assertIs(shared.call_args.kwargs["baseline"], b)
        with patch("h14d_resource_witness.validate_prefix",
                   side_effect=Hold("PREFIX_REFUSED")):
            with self.assertRaisesRegex(Hold, "PREFIX_REFUSED"):
                self.outer_check(b)


    def test_full_host_floor_all_phases_both_scopes(self):
        p = replace(self.parent, host_available_mib=MIN_HOST_MIB)
        b = replace(self.outer_baseline(), host_available_mib=MIN_HOST_MIB)
        f = replace(self.active, host_available_mib=MIN_HOST_MIB)
        z = replace(self.final, host_available_mib=MIN_HOST_MIB)
        mid = replace(f, start_ns=410, end_ns=450)
        for scope, baseline in (("DIRECT", None), ("RETAINED_OUTER", b)):
            with self.subTest(scope=scope):
                args = dict(selected=(0,1), launch_ns=200, expected_leaf=(1,11),
                            scope=scope, baseline=baseline)
                self.assertEqual(validate_prefix(p, f, **args)["status"],
                                 "RESOURCE_PREFIX_REFERENCE")
                self.assertEqual(evaluate(p, (f, mid, z), **args)["host_available_mib_sampled_min"],
                                 MIN_HOST_MIB)
                low = MIN_HOST_MIB-1
                for parent, first, expected in (
                        (replace(p, host_available_mib=low), f, "HOST_HEADROOM"),
                        (p, replace(f, host_available_mib=low), "HOST_MARGIN")):
                    with self.assertRaisesRegex(Hold, expected):
                        validate_prefix(parent, first, **args)
                    with self.assertRaisesRegex(Hold, expected):
                        evaluate(parent, (first, mid, z), **args)
                for samples in ((f, replace(mid, host_available_mib=low), z),
                                (f, mid, replace(z, host_available_mib=low))):
                    with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
                        evaluate(p, samples, **args)
                if baseline is not None:
                    args["baseline"] = replace(baseline, host_available_mib=low)
                    with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
                        validate_prefix(p, f, **args)
                    with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
                        evaluate(p, (f, mid, z), **args)

    def test_charged_bytes_never_discount_host_floor(self):
        # 8GiB available and 2GiB charged passed the former host formula.
        # The fixture does not establish whether that charge is reclaimable.
        f = replace(self.active, host_available_mib=8192, peak=2*GIB,
                    levels=(self.ancestor, replace(self.child, current=2*GIB)))
        z = replace(f, start_ns=500, end_ns=600, populated=0,
                    levels=(self.ancestor, replace(f.levels[-1], tasks=0)))
        for scope, baseline in (("DIRECT", None),
                                ("RETAINED_OUTER", self.outer_baseline())):
            args = dict(selected=(0,1), launch_ns=200, expected_leaf=(1,11),
                        scope=scope, baseline=baseline)
            with self.subTest(scope=scope):
                with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
                    validate_prefix(self.parent, f, **args)
                with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
                    evaluate(self.parent, (f,z), **args)


class LiveSampleTests(unittest.TestCase):
    setUp = ResourceWitnessTests.setUp
    check = ResourceWitnessTests.check
    def test_live_active_and_final_match_audit(self):
        active2 = replace(self.active, start_ns=410, end_ns=420, cpu_usec=150)
        args = dict(selected=(0, 1), launch_ns=200, expected_leaf=(1, 11))
        self.assertEqual(witness.validate_next_sample(self.parent, self.active,
                         active2, **args), self.child)
        self.assertEqual(witness.validate_next_sample(self.parent, active2,
                         self.final, **args).tasks, 0)
        self.check(samples=(self.active, active2, self.final))

    def test_live_refuses_resource_loss_gap_and_empty_reentry(self):
        args = dict(selected=(0, 1), launch_ns=200, expected_leaf=(1, 11))
        for bad in (
            replace(self.final, host_available_mib=10239),
            replace(self.final, start_ns=1_000_000_401, end_ns=1_000_000_500),
            replace(self.final, cpu_usec=99),
            replace(self.final, populated=1),
            replace(self.final, levels=(self.ancestor, replace(self.child, hard=CAP+1, tasks=0))),
        ):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                witness.validate_next_sample(self.parent, self.active, bad, **args)
        with self.assertRaises(Hold):
            witness.validate_next_sample(self.parent, self.final,
                                         replace(self.active, start_ns=610, end_ns=620), **args)


class ReaderPinTests(unittest.TestCase):
    def test_original_path_replacement_refuses_and_closes(self):
        with patch("h14d_resource_witness.I5._mount", return_value=(b"1", b"0:1")), \
             patch("h14d_resource_witness.I5._open_group", side_effect=[10, 11]), \
             patch("h14d_resource_witness.I5._identity", side_effect=lambda fd: (1, fd)), \
             patch("h14d_resource_witness.os.close") as close:
            with self.assertRaisesRegex(Hold, "SCOPE_CHANGED"):
                with Reader("/scope", ((1, 10),), leaf=False):
                    self.fail("replacement accepted")
            self.assertEqual({call.args[0] for call in close.call_args_list}, {10, 11})

    def test_pins_are_closed_on_exit_and_cannot_reopen(self):
        with patch("h14d_resource_witness.I5._mount", return_value=(b"1", b"0:1")), \
             patch("h14d_resource_witness.I5._open_group", return_value=10), \
             patch("h14d_resource_witness.I5._identity", return_value=(1, 10)), \
             patch("h14d_resource_witness.os.close"):
            reader = Reader("/scope", ((1, 10),), leaf=False)
            with reader:
                self.assertEqual(reader.fds, (10,))
            self.assertEqual(reader.fds, ())
            with self.assertRaises(Hold):
                with reader:
                    self.fail("reopened")


    def test_failed_observation_cannot_be_replaced_by_healthy_sample(self):
        for failure in (Hold("SCOPE_CHANGED"), OSError("unavailable"),
                        KeyboardInterrupt()):
            with self.subTest(failure=type(failure).__name__):
                with (patch("h14d_resource_witness.I5._mount", return_value=(b"1", b"0:1")),
                      patch("h14d_resource_witness.I5._open_group", return_value=10),
                      patch("h14d_resource_witness.I5._identity", return_value=(1, 10)),
                      patch("h14d_resource_witness.os.close")):
                    with Reader("/scope", ((1, 10),), leaf=False) as reader:
                        with patch.object(reader, "_sample", side_effect=[failure, object()]) as read:
                            with self.assertRaises(type(failure)):
                                reader.sample()
                            with self.assertRaisesRegex(Hold, "OBSERVATION_LOST"):
                                reader.sample()
                            self.assertEqual(read.call_count, 1)
                    self.assertEqual(reader.fds, ())
                    with self.assertRaisesRegex(Hold, "SCOPE_ALREADY_USED"):
                        with reader:
                            self.fail("failed original lifetime reopened")

    def test_sample_requires_active_scope_and_success_does_not_latch(self):
        reader = Reader("/scope", ((1, 10),), leaf=False)
        with self.assertRaisesRegex(Hold, "SCOPE_NOT_ACTIVE"):
            reader.sample()
        first, second = object(), object()
        with (patch("h14d_resource_witness.I5._mount", return_value=(b"1", b"0:1")),
              patch("h14d_resource_witness.I5._open_group", return_value=10),
              patch("h14d_resource_witness.I5._identity", return_value=(1, 10)),
              patch("h14d_resource_witness.os.close")):
            with reader:
                with patch.object(reader, "_sample", side_effect=[first, second]) as read:
                    self.assertIs(reader.sample(), first)
                    self.assertIs(reader.sample(), second)
                    self.assertEqual(read.call_count, 2)
            with self.assertRaisesRegex(Hold, "SCOPE_NOT_ACTIVE"):
                reader.sample()




    def test_retirement_read_does_not_restore_failed_audit(self):
        reader = Reader("/scope", ((1, 10),), leaf=True)
        reader.fds = (10,)
        reader.failed = True
        with patch.object(reader, "_check") as check, \
             patch.object(witness, "_read", side_effect=[b"populated 0\n"] * 2), \
             patch.object(witness, "_scalar", side_effect=[0, 0]):
            self.assertTrue(reader.retirement_empty())
            self.assertEqual(check.call_count, 2)
        self.assertTrue(reader.failed)
        with self.assertRaisesRegex(Hold, "OBSERVATION_LOST"):
            reader.sample()

    def test_retirement_refuses_nonempty_or_changing_counters(self):
        reader = Reader("/scope", ((1, 10),), leaf=True)
        reader.fds = (10,)
        for events, tasks in (
            ([b"populated 1\n"] * 2, [1, 1]),
            ([b"populated 0\n", b"populated 1\n"], [0, 1]),
            ([b"populated 0\n"] * 2, [0, 1]),
        ):
            with self.subTest(events=events, tasks=tasks), \
                 patch.object(reader, "_check"), \
                 patch.object(witness, "_read", side_effect=events), \
                 patch.object(witness, "_scalar", side_effect=tasks):
                self.assertFalse(reader.retirement_empty())

    def test_retirement_missing_counter_or_replaced_scope_refuses(self):
        reader = Reader("/scope", ((1, 10),), leaf=True)
        reader.fds = (10,)
        with patch.object(reader, "_check"), \
             patch.object(witness, "_read", return_value=b""), \
             patch.object(witness, "_scalar", return_value=0):
            with self.assertRaisesRegex(Hold, "RETIREMENT_COUNTER_UNKNOWN"):
                reader.retirement_empty()
        with patch.object(reader, "_check", side_effect=[None, Hold("SCOPE_CHANGED")]), \
             patch.object(witness, "_read", return_value=b"populated 0\n"), \
             patch.object(witness, "_scalar", return_value=0):
            with self.assertRaisesRegex(Hold, "SCOPE_CHANGED"):
                reader.retirement_empty()
        reader.fds = ()
        with self.assertRaisesRegex(Hold, "RETIREMENT_SCOPE_NOT_ACTIVE"):
            reader.retirement_empty()


class PreventiveSetupTests(unittest.TestCase):
    def test_exact_fixed_writes_before_readback(self):
        with patch.object(witness, "_empty_domain") as empty, \
             patch.object(witness, "_write_control") as write, \
             patch.object(witness, "_check_empty_limits") as check:
            witness._configure_empty(19, (0, 3))
            empty.assert_called_once_with(19)
            self.assertEqual(write.call_args_list, [
                call(19, "memory.max", b"6442450944"),
                call(19, "memory.swap.max", b"0"),
                call(19, "cpu.max", b"200000 100000"),
                call(19, "cpuset.cpus", b"0,3"),
                call(19, "pids.max", b"128"),
                call(19, "memory.oom.group", b"1"),
            ])
            check.assert_called_once_with(19, (0, 3))

    def test_existing_child_never_opened(self):
        with patch.object(witness.os, "mkdir", side_effect=FileExistsError), \
             patch.object(witness.os, "open") as opened:
            with self.assertRaises(FileExistsError):
                witness._fresh_child(19, "trial", None)
            opened.assert_not_called()

    def test_short_write_refuses_and_closes(self):
        with patch.object(witness.os, "open", return_value=20), \
             patch.object(witness.os, "write", return_value=0), \
             patch.object(witness.os, "close") as close:
            with self.assertRaisesRegex(Hold, "CONTROL_WRITE_SHORT"):
                witness._write_control(19, "memory.max", b"1")
            close.assert_called_once_with(20)

    def test_shared_parent_refused_before_io(self):
        parent = Reader("/system.slice/ollama.service", ((1, 10), (1, 11)), leaf=False)
        with patch.object(parent, "_check") as check:
            with self.assertRaisesRegex(Hold, "DEDICATED_PARENT_REQUIRED"):
                with witness.prepare_retained_trial(parent, selected=(0, 1)):
                    self.fail("adopted shared provider")
            check.assert_not_called()

    def test_readback_mismatch_refuses(self):
        level = Level((1, 11), 0, CAP, "unlimited", QUOTA, ((0, 1),), 0,
                      129, (0,) * 6)
        with patch.object(witness, "_empty_domain"), \
             patch.object(witness, "_level", return_value=level):
            with self.assertRaisesRegex(Hold, "PREVENTIVE_LIMIT_READBACK"):
                witness._check_empty_limits(19, (0, 1))


class LocalProfileTests(unittest.TestCase):
    setUp = ResourceWitnessTests.setUp
    outer_baseline = ResourceWitnessTests.outer_baseline

    def args(self):
        return dict(selected=(0, 1), launch_ns=200, expected_leaf=(1, 11),
                    scope="RETAINED_OUTER", baseline=self.outer_baseline(),
                    profile=witness.LOCAL_PROFILE)

    def test_local_full_preflight_and_absolute_live_reserve(self):
        args = self.args()
        active = replace(self.active, host_available_mib=4096)
        final = replace(self.final, host_available_mib=4096)
        self.assertEqual(validate_prefix(self.parent, active, **args)["status"],
                         "RESOURCE_PREFIX_REFERENCE")
        self.assertEqual(evaluate(self.parent, (active, final), **args)["resource_profile"],
                         witness.LOCAL_PROFILE)
        self.assertFalse(evaluate(self.parent, (active, final), **args)["permission_granted"])
        for bad in (replace(active, host_available_mib=4095),
                    replace(active, swap=1), replace(active, peak=CAP+1)):
            with self.assertRaises(Hold):
                validate_prefix(self.parent, bad, **args)
        with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
            evaluate(self.parent, (active, replace(final, host_available_mib=4095)), **args)

    def test_development_accepts_host_pressure_but_keeps_kernel_and_reserve_guards(self):
        profile = witness.DEVELOPMENT_PROFILE
        p = replace(self.parent, host_pressure=((1,50,100,100),(1,20,30,50)))
        args = self.args()
        args.update(profile=profile, baseline=replace(args["baseline"],
            host_pressure=((2,60,110,110),(2,30,40,60))))
        a = replace(self.active, host_available_mib=4096,
                    host_pressure=((5,70,120,200),(3,40,50,100)))
        z = replace(self.final, host_available_mib=4096,
                    host_pressure=((6,80,130,300),(4,50,60,200)))
        result = evaluate(p, (a,z), **args)
        self.assertEqual(result["resource_profile"], profile)
        self.assertIs(result["heart_pressure_qualified"], False)
        self.assertIs(result["permission_granted"], False)
        self.assertIs(result["production_authority"], False)
        with self.assertRaisesRegex(Hold, "HOST_PRESSURE"):
            evaluate(p, (a,z), **dict(args, profile=witness.LOCAL_PROFILE))
        with self.assertRaisesRegex(Hold, "HOST_HEADROOM"):
            validate_prefix(replace(p, host_available_mib=10239), a, **args)
        for bad in (replace(a, host_available_mib=4095), replace(a, swap=1),
                    replace(a, peak=CAP+1), replace(a, swap_max=1),
                    replace(a, levels=(*a.levels[:-1], replace(a.levels[-1],
                        events=(0,0,0,1,0,0))))):
            with self.assertRaises(Hold):
                validate_prefix(p, bad, **args)
        with self.assertRaisesRegex(Hold, "HOST_PRESSURE_CHANGED"):
            evaluate(p, (a,replace(z, host_pressure=((6,80,130,199),(4,50,60,200)))), **args)
        with self.assertRaisesRegex(Hold, "PRESSURE_UNKNOWN"):
            validate_prefix(p, replace(a, host_pressure=((False,70,120,200),(3,40,50,100))), **args)
        with self.assertRaisesRegex(Hold, "LOCAL_RETAINED_SCOPE_REQUIRED"):
            validate_prefix(p, a, **dict(args, scope="DIRECT", baseline=None))

    def test_development_shared_slice_activity_is_observational_only(self):
        shared = replace(self.ancestor, identity=(1,9))
        def prepend(sample, slice_level=shared):
            return replace(sample, levels=(slice_level,*sample.levels))
        p = prepend(self.parent)
        b = prepend(self.outer_baseline())
        busy = replace(shared, events=(1,2,0,0,0,0))
        a = prepend(self.active, busy)
        z = prepend(self.final, replace(busy, events=(2,3,0,0,0,0)))
        args = dict(self.args(), profile=witness.DEVELOPMENT_PROFILE, baseline=b)
        self.assertEqual(evaluate(p,(a,z),**args)["resource_profile"],
                         witness.DEVELOPMENT_PROFILE)
        for profile in (witness.HOSTED_PROFILE,witness.LOCAL_PROFILE):
            with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED"):
                evaluate(p,(a,z),**dict(args,profile=profile))
        for event_index, field in ((2,"EVENT_MAX"),(3,"EVENT_OOM"),
                                   (4,"EVENT_OOM_KILL"),(5,"EVENT_OOM_GROUP_KILL")):
            events = list(busy.events)
            events[event_index] = 1
            bad = prepend(self.final,replace(busy,events=tuple(events)))
            with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
                evaluate(p,(a,bad),**args)
            self.assertEqual(raised.exception.ancestor_change,
                witness.AncestorChange("SHARED_SLICE",field))
        with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
            evaluate(p,(a,prepend(self.final)),**args)
        self.assertEqual(raised.exception.ancestor_change,
            witness.AncestorChange("SHARED_SLICE","EVENT_ROLLBACK"))
        for field, label, value in (("identity","IDENTITY",(1,99)),
                ("hard","MEMORY_MAX",30*GIB),("high","MEMORY_HIGH",30*GIB),
                ("quota","CPU_QUOTA",(400000,100000)),("cpus","CPUSET",((0,4),)),
                ("pids_max","PIDS_MAX",1024)):
            with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
                evaluate(p,(a,prepend(self.final,replace(busy,**{field:value}))),**args)
            self.assertEqual(raised.exception.ancestor_change,
                witness.AncestorChange("SHARED_SLICE",label))
        dedicated = replace(self.ancestor,events=(1,0,0,0,0,0))
        bad = replace(z,levels=(z.levels[0],dedicated,z.levels[-1]))
        with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
            evaluate(p,(a,bad),**args)
        self.assertEqual(raised.exception.ancestor_change,
            witness.AncestorChange("DEDICATED_UNIT","EVENT_LOW"))
        with self.assertRaisesRegex(Hold,"LEAF_RESOURCE_EVENT"):
            evaluate(p,(a,replace(z,levels=(*z.levels[:-1],
                replace(z.levels[-1],events=(1,0,0,0,0,0))))),**args)
        # A one-level or otherwise unidentified ancestor never gets the exception.
        with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
            evaluate(self.parent,(self.active,replace(self.final,
                levels=(dedicated,self.final.levels[-1]))),
                **dict(self.args(),profile=witness.DEVELOPMENT_PROFILE))
        self.assertEqual(raised.exception.ancestor_change,
            witness.AncestorChange("OTHER","EVENT_LOW"))

    def test_development_shared_counter_rollback_above_baseline_and_third_ancestor(self):
        def slice_level(value):
            return replace(self.ancestor, identity=(1,9),
                           events=(value,value,0,0,0,0))
        def prepend(sample, value):
            return replace(sample, levels=(slice_level(value),*sample.levels))
        p = prepend(self.parent,100)
        b = prepend(self.outer_baseline(),105)
        a = prepend(self.active,110)
        z = prepend(self.final,107)
        args = dict(self.args(), profile=witness.DEVELOPMENT_PROFILE, baseline=b)
        for baseline, first, final in ((b,a,z),
                (prepend(self.outer_baseline(),110),prepend(self.active,107),
                 prepend(self.final,115))):
            with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
                evaluate(p,(first,final),**dict(args,baseline=baseline))
            self.assertEqual(raised.exception.ancestor_change,
                witness.AncestorChange("SHARED_SLICE","EVENT_ROLLBACK"))
        extra = replace(self.ancestor,identity=(1,8))
        def add_level(sample):
            return replace(sample,levels=(extra,*sample.levels))
        with self.assertRaisesRegex(Hold,"ANCESTOR_CHANGED") as raised:
            evaluate(add_level(p),(add_level(a),add_level(z)),
                     **dict(args,baseline=add_level(b)))
        self.assertEqual(raised.exception.ancestor_change,
            witness.AncestorChange("OTHER","EVENT_LOW"))

    def test_local_preflight_does_not_use_live_floor(self):
        args = self.args()
        with self.assertRaisesRegex(Hold, "HOST_HEADROOM"):
            validate_prefix(replace(self.parent, host_available_mib=10239), self.active, **args)
        args["baseline"] = replace(args["baseline"], host_available_mib=10239)
        with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
            validate_prefix(self.parent, self.active, **args)

    def test_hosted_unchanged_and_no_direct_local(self):
        args = self.args()
        args["profile"] = witness.HOSTED_PROFILE
        with self.assertRaisesRegex(Hold, "HOST_MARGIN"):
            validate_prefix(self.parent, replace(self.active, host_available_mib=4096), **args)
        args.update(profile=witness.LOCAL_PROFILE, scope="DIRECT", baseline=None)
        with self.assertRaisesRegex(Hold, "LOCAL_RETAINED_SCOPE_REQUIRED"):
            validate_prefix(self.parent, self.active, **args)
        args["profile"] = "auto"
        with self.assertRaisesRegex(Hold, "RESOURCE_PROFILE_INVALID"):
            validate_prefix(self.parent, self.active, **args)

    def test_profile_parent_separation_before_io(self):
        for name, profile in (
            ("forest-first-light-" + "a"*32, witness.LOCAL_PROFILE),
            ("forest-local-first-light-" + "a"*32, witness.HOSTED_PROFILE),
            ("ollama", witness.LOCAL_PROFILE),
        ):
            parent = Reader("/system.slice/" + name + ".service",
                            ((1, 10), (1, 11)), leaf=False)
            with patch.object(parent, "_check") as check:
                with self.assertRaisesRegex(Hold, "DEDICATED_PARENT_REQUIRED"):
                    with witness.prepare_retained_trial(parent, selected=(0, 1), profile=profile):
                        self.fail("wrong parent")
                check.assert_not_called()



class LocalHistoricalPressureTests(unittest.TestCase):
    setUp = ResourceWitnessTests.setUp
    outer_baseline = ResourceWitnessTests.outer_baseline

    def args(self, baseline):
        return dict(selected=(0,1), launch_ns=200, expected_leaf=(1,11),
                    scope="RETAINED_OUTER", baseline=baseline, profile=witness.LOCAL_PROFILE)

    def test_local_decay_with_no_new_stalls_and_hosted_refusal(self):
        p = replace(self.parent, host_pressure=((0,4,10,10),(0,4,10,5)))
        b = replace(self.outer_baseline(), host_pressure=((0,4,9,10),(0,4,9,5)))
        a = replace(self.active, host_pressure=((0,3,9,10),(0,3,9,5)))
        z = replace(self.final, host_pressure=((0,2,8,10),(0,2,8,5)))
        args = self.args(b)
        self.assertEqual(evaluate(p,(a,z),**args)["resource_profile"], witness.LOCAL_PROFILE)
        with self.assertRaisesRegex(Hold,"HOST_PRESSURE"):
            evaluate(p,(a,z),**dict(args,profile=witness.HOSTED_PROFILE))

    def test_local_refuses_recent_pressure_excess_history_and_any_stall_change(self):
        p = replace(self.parent, host_pressure=((0,4,10,10),(0,4,10,5)))
        args = self.args(replace(self.outer_baseline(),host_pressure=p.host_pressure))
        a = replace(self.active,host_pressure=p.host_pressure)
        for row in ((1,4,10,10),(0,5,10,10),(0,4,11,10),
                    (0,4,10,11),(0,4,10,9)):
            for index in (0,1):
                v = row if index == 0 else (*row[:3], row[3]-5)
                pressure = list(p.host_pressure)
                pressure[index] = v
                bad = replace(self.final,host_pressure=tuple(pressure))
                with self.subTest(row=row,index=index), self.assertRaises(Hold):
                    evaluate(p,(a,bad),**args)

    def test_reader_pair_retains_total_continuity_and_hosted_exactness(self):
        before = ((0,4,10,10),(0,4,10,5))
        after = ((0,3,9,10),(0,3,9,5))
        self.assertTrue(witness._pressure_matches(before,after,witness.LOCAL_PROFILE))
        self.assertFalse(witness._pressure_matches(before,after,witness.HOSTED_PROFILE))
        self.assertFalse(witness._pressure_matches(before,
                         ((0,3,9,11),after[1]),witness.LOCAL_PROFILE))
        with self.assertRaisesRegex(Hold,"HOST_PRESSURE"):
            witness._pressure_matches(((1,4,10,10),before[1]),after,witness.LOCAL_PROFILE)
        with self.assertRaisesRegex(Hold,"DEDICATED_PARENT_REQUIRED"):
            Reader("/system.slice/ollama.service",((1,10),(1,11)),
                   leaf=False,profile=witness.LOCAL_PROFILE)

    def test_local_reader_does_not_rebaseline_after_gap_stall(self):
        reader = Reader("/system.slice/forest-local-first-light-"+"a"*32+".service",
                        ((1,10),(1,11)),leaf=False,profile=witness.LOCAL_PROFILE)
        reader.fds=(10,11)
        before=((0,4,10,10),(0,4,10,5))
        after=((0,3,9,10),(0,3,9,5))
        changed=((0,3,9,11),(0,3,9,5))
        with patch.object(reader,"_check"), patch.object(witness,"_host_memory_available_mib",return_value=14000), \
             patch.object(witness,"_level",return_value=self.ancestor), \
             patch.object(witness,"_host_pressure",side_effect=[before,after,changed,changed]):
            self.assertEqual(reader.sample().host_pressure,after)
            with self.assertRaisesRegex(Hold,"HOST_PRESSURE_CHANGED") as raised:
                reader.sample()
            self.assertEqual(raised.exception.pressure_change,
                             witness.PressureChange("BETWEEN_READS","INCREASE_LT_1MS","UNCHANGED"))
            with self.assertRaisesRegex(Hold,"OBSERVATION_LOST"):
                reader.sample()


    def test_pressure_refusal_retains_fixed_reason_and_bounded_categories(self):
        before = ((0,4,10,200000),(0,4,10,100000))
        for comparison, reason in (("WITHIN_READ", "HOST_PRESSURE_CHANGED_DURING_READ"),
                                   ("BETWEEN_READS", "HOST_PRESSURE_CHANGED"),
                                   ("PARENT_TO_SAMPLE", "HOST_PRESSURE_CHANGED")):
            for delta, category in ((-1,"ROLLBACK"), (1,"INCREASE_LT_1MS"),
                                    (999,"INCREASE_LT_1MS"), (1000,"INCREASE_1_TO_LT_100MS"),
                                    (99999,"INCREASE_1_TO_LT_100MS"),
                                    (100000,"INCREASE_GE_100MS")):
                for row in (0,1):
                    after = list(before)
                    after[row] = (*after[row][:3], after[row][3]+delta)
                    with self.subTest(comparison=comparison,delta=delta,row=row):
                        with self.assertRaises(Hold) as raised:
                            witness._require_pressure_match(before,tuple(after),witness.LOCAL_PROFILE,
                                                            comparison=comparison)
                        error = raised.exception
                        self.assertEqual(error.args,(reason,))
                        expected = ("UNCHANGED",category) if row else (category,"UNCHANGED")
                        self.assertEqual(error.pressure_change,
                                         witness.PressureChange(comparison,*expected))
                        self.assertNotIn(str(before[0][3]),str(error))

    def test_local_pair_acceptance_and_hosted_failure_unchanged(self):
        before=((0,4,10,10),(0,4,10,5))
        after=((0,3,9,10),(0,3,9,5))
        self.assertIsNone(witness._require_pressure_match(before,after,witness.LOCAL_PROFILE,
                                                         comparison="BETWEEN_READS"))
        with self.assertRaises(Hold) as raised:
            witness._require_pressure_match(before,after,witness.HOSTED_PROFILE,
                                            comparison="WITHIN_READ")
        self.assertEqual(raised.exception.args,("HOST_PRESSURE_CHANGED_DURING_READ",))
        self.assertFalse(hasattr(raised.exception,"pressure_change"))
        for invalid, reason in ((((1,4,10,10),before[1]),"HOST_PRESSURE"),
                                (((False,4,10,10),before[1]),"PRESSURE_UNKNOWN")):
            with self.assertRaises(Hold) as raised:
                witness._require_pressure_match(before,invalid,witness.LOCAL_PROFILE,
                                                comparison="BETWEEN_READS")
            self.assertEqual(raised.exception.args,(reason,))
            self.assertFalse(hasattr(raised.exception,"pressure_change"))

    def test_scope_sample_retains_parent_comparison_evidence(self):
        before=((0,4,10,10),(0,4,10,5))
        after=((0,3,9,11),(0,3,9,5))
        p = replace(self.parent,host_pressure=before)
        a = replace(self.active,host_pressure=before)
        b = replace(self.outer_baseline(),host_pressure=before)
        z = replace(self.final,host_pressure=after)
        with self.assertRaises(Hold) as raised:
            evaluate(p,(a,z),**self.args(b))
        self.assertEqual(raised.exception.args,("HOST_PRESSURE_CHANGED",))
        self.assertEqual(raised.exception.pressure_change,
                         witness.PressureChange("PARENT_TO_SAMPLE","INCREASE_LT_1MS","UNCHANGED"))



class ReaderCostTests(unittest.TestCase):
    def reader(self):
        reader = Reader("/scope", ((1, 10),), leaf=False)
        reader.fds = (123,)
        return reader

    def test_sample_cost_aggregate_without_sample_schema_change(self):
        reader = self.reader()
        first, second = object(), object()
        self.assertIsNone(reader.observer_cost_reference()["thread_cpu_ns_sum"])
        with patch.object(reader, "_observer_clock", side_effect=[100, 140, 200, 260]), \
                patch.object(reader, "_sample", side_effect=[first, second]):
            self.assertIs(reader.sample(), first)
            self.assertIs(reader.sample(), second)
        result = reader.observer_cost_reference()
        self.assertEqual(result["sample_attempts"], 2)
        self.assertEqual(result["thread_cpu_ns_sum"], 100)
        self.assertEqual(result["thread_cpu_ns_max"], 60)
        self.assertFalse(result["total_monitor_overhead_established"])
        self.assertFalse(result["model_cpu_requirement_established"])
        self.assertFalse(result["permission_granted"])

    def test_failed_sample_cost_and_original_latch(self):
        reader = self.reader()
        with patch.object(reader, "_observer_clock", side_effect=[100, 140]), \
                patch.object(reader, "_sample", side_effect=Hold("ORIGINAL_FAILURE")):
            with self.assertRaisesRegex(Hold, "ORIGINAL_FAILURE"):
                reader.sample()
            with self.assertRaisesRegex(Hold, "OBSERVATION_LOST"):
                reader.sample()
        result = reader.observer_cost_reference()
        self.assertTrue(result["original_audit_failed"])
        self.assertEqual(result["sample_attempts"], 1)
        self.assertEqual(result["thread_cpu_ns_sum"], 40)

    def test_unknown_cost_is_sticky_without_invalidating_valid_sample(self):
        for clocks in ([None, 140, 200, 260], [140, 100, 200, 260]):
            reader = self.reader()
            with patch.object(reader, "_observer_clock", side_effect=clocks), \
                    patch.object(reader, "_sample", return_value=object()):
                reader.sample()
                reader.sample()
            result = reader.observer_cost_reference()
            self.assertEqual(result["sample_attempts"], 2)
            self.assertIsNone(result["thread_cpu_ns_sum"])
            self.assertIsNone(result["thread_cpu_ns_max"])
            self.assertFalse(reader.failed)

    def test_missing_thread_clock_is_diagnostic_unknown(self):
        reader = self.reader()
        with patch("h14d_resource_witness.time.thread_time_ns", side_effect=OSError), \
                patch.object(reader, "_sample", return_value=object()):
            reader.sample()
        self.assertIsNone(reader.observer_cost_reference()["thread_cpu_ns_sum"])
        self.assertFalse(reader.failed)



class ObserverCostProbeTests(unittest.TestCase):
    def run_probe(self, *, count=3, failure=None):
        import os
        import tempfile
        import heart_observer_cost_probe as probe
        with tempfile.TemporaryDirectory() as root:
            with patch.object(witness.I5, "_mount", return_value=(b"1", b"0:1")), \
                 patch.object(witness.I5, "_open_group",
                              side_effect=lambda _: os.open(root, os.O_RDONLY | os.O_DIRECTORY)), \
                 patch.object(Reader, "_sample", return_value=object(),
                              side_effect=failure) as read:
                result = probe.measure("/fixture", samples=count)
                return result, read.call_count

    def test_real_clock_and_descriptor_lifetime(self):
        report, calls = self.run_probe()
        self.assertEqual(calls, 3)
        self.assertEqual(report["completed_samples"], 3)
        self.assertEqual(report["status"], "OBSERVED")
        cost = report["reader_cost"]
        self.assertEqual(cost["sample_attempts"], 3)
        self.assertGreaterEqual(cost["thread_cpu_ns_sum"], cost["thread_cpu_ns_max"])
        self.assertGreaterEqual(report["probe_process_cpu_ns"], cost["thread_cpu_ns_sum"])
        self.assertGreater(report["probe_elapsed_ns"], 0)
        self.assertFalse(report["original_runtime_audit"])
        self.assertFalse(report["total_monitor_overhead_established"])
        self.assertFalse(report["permission_granted"])
        self.assertNotIn("/fixture", str(report))

    def test_failure_is_retained_without_retry(self):
        report, calls = self.run_probe(count=3, failure=Hold("ORIGINAL_FAILURE"))
        self.assertEqual(calls, 1)
        self.assertEqual(report["completed_samples"], 0)
        self.assertEqual(report["status"], "OBSERVATION_HOLD")
        self.assertEqual(report["reader_cost"]["sample_attempts"], 1)
        self.assertTrue(report["reader_cost"]["original_audit_failed"])

    def test_refusal_reference_preserves_fixed_reason_without_retry(self):
        report, calls = self.run_probe(failure=Hold("HOST_PRESSURE_CHANGED_DURING_READ"))
        self.assertEqual(calls, 1)
        self.assertEqual(report["completed_samples"], 0)
        self.assertEqual(report["refusal"], {
            "phase": "SAMPLE", "reason": "HOST_PRESSURE_CHANGED_DURING_READ",
            "counter_reference": None})
        self.assertTrue(report["reader_cost"]["original_audit_failed"])

    def test_io_refusal_only_exports_allowlisted_counter(self):
        import errno
        for filename, expected in (("memory.peak", "memory.peak"),
                                   ("/private/scope/token", None)):
            report, calls = self.run_probe(failure=OSError(
                errno.ENOENT, "PRIVATE_MESSAGE", filename))
            self.assertEqual(calls, 1)
            self.assertEqual(report["refusal"], {
                "phase": "SAMPLE", "reason": "COUNTER_OR_SCOPE_MISSING",
                "counter_reference": expected})
            self.assertNotIn("PRIVATE_MESSAGE", str(report))
            self.assertNotIn("/private/scope/token", str(report))

    def test_unknown_exception_text_not_exported(self):
        report, calls = self.run_probe(failure=Hold("PRIVATE_EXCEPTION"))
        self.assertEqual(calls, 1)
        self.assertEqual(report["refusal"]["reason"], "OBSERVATION_REASON_UNAVAILABLE")
        self.assertNotIn("PRIVATE_EXCEPTION", str(report))

    def test_count_and_root_refused_before_open(self):
        import heart_observer_cost_probe as probe
        with patch.object(witness.I5, "_open_group") as opened:
            for count in (0, 9, True, None):
                with self.assertRaisesRegex(ValueError, "INVALID_PROBE_COUNT"):
                    probe.measure("/fixture", samples=count)
            with self.assertRaises(witness.I5.CgroupRefusal):
                probe.measure("/")
            opened.assert_not_called()


if __name__ == "__main__":
    unittest.main(verbosity=2)
