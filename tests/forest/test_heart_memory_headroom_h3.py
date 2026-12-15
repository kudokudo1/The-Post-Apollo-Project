import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "forest"))
import heart_memory_headroom_h3 as H

M = 1024 * 1024


class HeadroomTests(unittest.TestCase):
    def test_parent_bottleneck(self):
        first = (H.Level(800*M, 1000*M, "unlimited"),
                 H.Level(100*M, 900*M, "unlimited"))
        second = (H.Level(850*M, 1000*M, "unlimited"), first[1])
        result = H._summarize(first, second, 800, 700)
        self.assertEqual(result["sampled_memory_headroom_hint_mib"], 150)
        self.assertEqual(result["visible_hard_limit_headroom_mib"], 150)

    def test_high_threshold_and_round_down(self):
        levels = (H.Level(10*M+1, 100*M, 20*M),)
        result = H._summarize(levels, levels, 100, 100)
        self.assertEqual(result["visible_high_threshold_headroom_mib"], 9)
        self.assertEqual(result["sampled_memory_headroom_hint_mib"], 9)

    def test_host_limit_and_unlimited_distinct(self):
        levels = (H.Level(10*M, "unlimited", "unlimited"),)
        result = H._summarize(levels, levels, 20, 19)
        self.assertIsNone(result["visible_hard_limit_headroom_mib"])
        self.assertIsNone(result["visible_high_threshold_headroom_mib"])
        self.assertEqual(result["sampled_memory_headroom_hint_mib"], 19)

    def test_over_limit_zero(self):
        levels = (H.Level(100*M, 90*M, 80*M),)
        self.assertEqual(H._summarize(levels, levels, 100, 100)
                         ["sampled_memory_headroom_hint_mib"], 0)

    def test_changed_limit_refused(self):
        with self.assertRaisesRegex(H.I5.CgroupRefusal, "MEMORY_LIMIT_CHANGED"):
            H._summarize((H.Level(1, 2, 3),), (H.Level(1, 3, 3),), 100, 100)

    def test_missing_host_refused(self):
        levels = (H.Level(1, 2, 3),)
        for value in (None, True, -1):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "HOST_MEMORY_UNAVAILABLE"):
                H._summarize(levels, levels, value, 100)

    def test_empty_hierarchy_refused(self):
        with self.assertRaisesRegex(H.I5.CgroupRefusal, "INCOMPLETE_HIERARCHY"):
            H._summarize((), (), 100, 100)

    def test_actual_fd_reads_and_invalid_counters(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root)
            (path / "memory.current").write_text("123\n")
            (path / "memory.max").write_text("max\n")
            (path / "memory.high").write_text("500\n")
            fd = os.open(root, os.O_RDONLY | os.O_DIRECTORY)
            try:
                self.assertEqual(H._read_level(fd), H.Level(123, "unlimited", 500))
                (path / "memory.high").write_text("garbage\n")
                with self.assertRaises(H.I5.CgroupRefusal):
                    H._read_level(fd)
                (path / "memory.high").unlink()
                (path / "memory.high").symlink_to(path / "memory.current")
                with self.assertRaises(OSError):
                    H._read_level(fd)
            finally:
                os.close(fd)

    def test_observe_real_fixture_directories(self):
        with tempfile.TemporaryDirectory() as root:
            p = Path(root)
            for level, current, limit in ((p/"parent", 50*M, 100*M),
                                          (p/"parent"/"child", 10*M, 80*M)):
                level.mkdir()
                (level/"memory.current").write_text(str(current))
                (level/"memory.max").write_text(str(limit))
                (level/"memory.high").write_text("max")
            def open_group(parts):
                return os.open(p.joinpath(*parts), os.O_RDONLY | os.O_DIRECTORY)
            with patch.object(H.I5, "_open_group", side_effect=open_group), \
                 patch.object(H.I5, "_mount", return_value=("mount", "device")), \
                 patch.object(H, "_host_memory_available_mib", return_value=1000):
                result = H.observe("/parent/child")
            self.assertEqual(result["sampled_memory_headroom_hint_mib"], 50)
            self.assertEqual(result["visible_nonroot_levels_sampled"], 2)
            for key in ("runtime_identity_verified", "complete_host_hierarchy_verified",
                        "atomic_snapshot", "allocatable_memory_established",
                        "safe_to_start_inference", "resource_reserved", "permission_granted",
                        "production_authority"):
                self.assertIs(result[key], False)
            self.assertNotIn("/parent", str(result))
            self.assertNotIn(root, str(result))

    def test_invalid_group_refused(self):
        for path in ("/", "/../bad", "relative", "/a//b"):
            with self.assertRaises(H.I5.CgroupRefusal):
                H.observe(path)

    def test_mount_change_refused(self):
        with tempfile.TemporaryDirectory() as root:
            p = Path(root)
            for name, content in (("memory.current", "10"), ("memory.max", "100"),
                                  ("memory.high", "max")):
                (p/name).write_text(content)
            with patch.object(H.I5, "_open_group",
                              side_effect=lambda _: os.open(root, os.O_RDONLY | os.O_DIRECTORY)), \
                 patch.object(H.I5, "_mount", side_effect=[("a","b"),("c","d")]), \
                 patch.object(H, "_host_memory_available_mib", return_value=100):
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "CGROUP_SCOPE_CHANGED"):
                    H.observe("/fixture")

    def test_native_self_group_read_if_supported(self):
        if sys.platform != "linux":
            self.skipTest("Linux only")
        path = next((line[3:] for line in Path("/proc/self/cgroup").read_text().splitlines()
                     if line.startswith("0::")), None)
        if not path or path == "/":
            self.skipTest("No explicit non-root self group")
        try:
            result = H.observe(path)
        except H.I5.CgroupRefusal as exc:
            self.skipTest("Native hierarchy unsupported: " + str(exc))
        self.assertGreaterEqual(result["sampled_memory_headroom_hint_mib"], 0)
        self.assertFalse(result["safe_to_start_inference"])


class PressureTests(unittest.TestCase):
    PSI = b"some avg10=0.25 avg60=1.10 avg300=0.00 total=100\nfull avg10=0.00 avg60=0.10 avg300=0.00 total=20\n"
    EVENTS = b"low 0\nhigh 1\nmax 2\noom 0\noom_kill 0\n"

    def test_exact_parse_units_and_optional_events(self):
        first = (H._pressure(self.PSI), H._events(self.EVENTS))
        second = (H._pressure(self.PSI.replace(b"total=100", b"total=150")),
                  H._events(self.EVENTS.replace(b"high 1", b"high 3")))
        out = H._pressure_summary(first, second)
        self.assertEqual(out["psi"]["some"]["avg10_hundredths_percent"], 25)
        self.assertEqual(out["psi"]["some"]["avg60_hundredths_percent"], 110)
        self.assertEqual(out["psi"]["some"]["observed_delta_us"], 50)
        self.assertEqual(out["events_observed_delta"]["high"], 2)
        self.assertIsNone(out["events_total"]["oom_group_kill"])
        self.assertFalse(out["pressure_free_established"])

    def test_malformed_pressure_refused(self):
        for raw in (b"", self.PSI.splitlines()[0], self.PSI+self.PSI,
                    self.PSI.replace(b"0.25", b"100.01"),
                    self.PSI.replace(b"0.25", b"nan"),
                    self.PSI.replace(b"total=100", b"total=-1"),
                    self.PSI.replace(b"total=100", b"total=9223372036854775808")):
            with self.subTest(raw=raw), self.assertRaises(H.I5.CgroupRefusal):
                H._pressure(raw)

    def test_invalid_events_refused(self):
        for raw in (b"", self.EVENTS.replace(b"oom_kill 0\n", b""),
                    self.EVENTS+self.EVENTS, self.EVENTS.replace(b"max 2", b"max -1"),
                    self.EVENTS.replace(b"max 2", b"max 9223372036854775808")):
            with self.subTest(raw=raw), self.assertRaises(H.I5.CgroupRefusal):
                H._events(raw)

    def test_counter_reset_and_key_change_refused(self):
        first = (H._pressure(self.PSI), H._events(self.EVENTS))
        for second in (
            (H._pressure(self.PSI.replace(b"total=100", b"total=99")), first[1]),
            (first[0], H._events(self.EVENTS.replace(b"max 2", b"max 1"))),
            (first[0], H._events(self.EVENTS+b"oom_group_kill 0\n")),
        ):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "MEMORY_COUNTER_CONTINUITY_LOST"):
                H._pressure_summary(first, second)

    def test_existing_observer_opt_in_and_fd_boundaries(self):
        with tempfile.TemporaryDirectory() as root:
            path = Path(root)
            for name, value in (("memory.current", b"10"), ("memory.max", b"100"),
                                ("memory.high", b"max"), ("memory.pressure", self.PSI),
                                ("memory.events", self.EVENTS)):
                (path/name).write_bytes(value)
            with patch.object(H.I5, "_open_group",
                              side_effect=lambda _: os.open(root, os.O_RDONLY | os.O_DIRECTORY)), \
                 patch.object(H.I5, "_mount", return_value=("mount","device")), \
                 patch.object(H, "_host_memory_available_mib", return_value=100):
                ordinary = H.observe("/fixture")
                observed = H.observe("/fixture", pressure=True)
                self.assertNotIn("selected_cgroup_pressure", ordinary)
                self.assertEqual(observed["selected_cgroup_pressure"]["events_observed_delta"]["oom"], 0)
                self.assertFalse(observed["safe_to_start_inference"])
                self.assertNotIn(root, str(observed))
                (path/"memory.pressure").unlink()
                with self.assertRaises(H.I5.CgroupRefusal):
                    H.observe("/fixture", pressure=True)
                (path/"memory.pressure").symlink_to(path/"memory.events")
                with self.assertRaises(H.I5.CgroupRefusal):
                    H.observe("/fixture", pressure=True)
                self.assertNotIn("selected_cgroup_pressure", H.observe("/fixture"))

    def test_native_pressure_optional(self):
        if sys.platform != "linux":
            self.skipTest("Linux only")
        path = next((line[3:] for line in Path("/proc/self/cgroup").read_text().splitlines()
                     if line.startswith("0::")), None)
        if not path or path == "/":
            self.skipTest("No explicit non-root self group")
        try:
            observed = H.observe(path, pressure=True)
        except H.I5.CgroupRefusal as exc:
            self.skipTest("Native pressure unsupported: " + str(exc))
        self.assertGreaterEqual(observed["selected_cgroup_pressure"]["events_total"]["oom"], 0)
        self.assertFalse(observed["safe_to_start_inference"])


class HighChangeTests(unittest.TestCase):
    def test_live_threshold_reference_uses_actual_reads_without_writes(self):
        with tempfile.TemporaryDirectory() as root:
            parent = Path(root)/"parent"
            leaf = parent/"child"
            parent.mkdir()
            leaf.mkdir()
            for path, charge, hard, high in ((parent, 100, 8192, 8192),
                                             (leaf, 80, 4096, 2048)):
                for name, value in (("memory.current", charge*M),
                                    ("memory.max", hard*M), ("memory.high", high*M)):
                    (path/name).write_text(str(value))
            (leaf/"memory.pressure").write_bytes(
                b"some avg10=0.00 avg60=0.00 avg300=0.00 total=0\n"
                b"full avg10=0.00 avg60=0.00 avg300=0.00 total=0\n")
            (leaf/"memory.events").write_bytes(PressureTests.EVENTS)
            ids = tuple((p.stat().st_dev, p.stat().st_ino) for p in (parent, leaf))
            mount = (b"12", b"0:1")
            change = H.HighChange(mount, ids, 4096*M, 2048*M, 3072*M, 4096, 128)
            with patch.object(H.I5, "_open_group",
                              side_effect=lambda parts: os.open(Path(root).joinpath(*parts), os.O_RDONLY | os.O_DIRECTORY)), \
                 patch.object(H.I5, "_mount", return_value=mount), \
                 patch.object(H, "_host_memory_available_mib", return_value=8192), \
                 patch.object(H, "_host_pressure", return_value=H._pressure(
                     (leaf/"memory.pressure").read_bytes())):
                result = H.observe("/parent/child", pressure=True, high_change=change)
                self.assertEqual(result["high_change_review"]["direction"], "expand")
                self.assertEqual(result["high_change_review"]["released_memory_credit_bytes"], 0)
                self.assertFalse(result["permission_granted"])
                self.assertFalse(result["high_change_review"]["controller_written"])
                self.assertEqual((leaf/"memory.high").read_text(), str(2048*M))
                from dataclasses import replace
                for other, reason in (
                    (replace(change, target_high=128*M), "HIGH_BELOW_CHARGE_MARGIN"),
                    (replace(change, expected_high=1024*M), "HIGH_CHANGE_STALE"),
                    (replace(change, target_high=8192*M), "HIGH_ABOVE_FIXED_HARD_CAP"),
                    (replace(change, identities=(ids[0], (1, 999))), "HIGH_CHANGE_SCOPE_MISMATCH"),
                    (replace(change, reserve_mib=8192), "HIGH_CHANGE_HOST_RESERVE"),
                ):
                    with self.subTest(reason=reason), self.assertRaisesRegex(H.I5.CgroupRefusal, reason):
                        H.observe("/parent/child", pressure=True, high_change=other)
                shrink = H.observe("/parent/child", pressure=True,
                                  high_change=replace(change, target_high=1024*M))
                self.assertEqual(shrink["high_change_review"]["direction"], "contract")
                self.assertEqual(shrink["high_change_review"]["released_memory_credit_bytes"], 0)
                (parent/"memory.high").write_text(str(1000*M))
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_ANCESTOR_HEADROOM"):
                    H.observe("/parent/child", pressure=True, high_change=change)
                (parent/"memory.high").write_text(str(8192*M))
                (leaf/"memory.pressure").write_bytes(PressureTests.PSI)
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_PRESSURE"):
                    H.observe("/parent/child", pressure=True, high_change=change)

    def test_exact_review_validation(self):
        from dataclasses import replace
        c = H.HighChange((b"12", b"0:1"), ((1, 2),), 4096*M, 2048*M, 1024*M, 4096, 128)
        for changes in (dict(expected_hard="unlimited"), dict(target_high=True),
                        dict(target_high=1), dict(reserve_mib=0),
                        dict(charge_margin_mib=0), dict(target_high=2048*M),
                        dict(identities=((1,2),(1,2)))):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "INVALID_HIGH_CHANGE"):
                replace(c, **changes)
        with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_REQUIRES_PRESSURE"):
            H.observe("/scope", high_change=c)


    def test_fluctuating_charge_uses_both_conservative_bounds(self):
        c = H.HighChange((b"12", b"0:1"), ((1, 2),), 4096*M, 2048*M,
                         3072*M, 4096, 128)
        quiet = H._pressure(b"some avg10=0.00 avg60=0.00 avg300=0.00 total=0\n"
                            b"full avg10=0.00 avg60=0.00 avg300=0.00 total=0\n")
        p = (quiet, H._events(PressureTests.EVENTS))
        first = (H.Level(1024*M, 4096*M, 2048*M),)
        second = (H.Level(2048*M, 4096*M, 2048*M),)
        for a, b in ((first, second), (second, first)):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_HOST_RESERVE"):
                H._review_high(c, a, b, 5120, p, p, quiet, quiet)
            result = H._review_high(c, a, b, 6144, p, p, quiet, quiet)
            self.assertEqual(result["prospective_growth_bytes"], 2048*M)
            self.assertEqual(result["charged_bytes_sampled_max"], 2048*M)
            self.assertEqual(result["charged_bytes_sampled_min"], 1024*M)

    def test_host_pressure_independent_of_leaf(self):
        c = H.HighChange((b"12", b"0:1"), ((1, 2),), 4096*M, 2048*M,
                         3072*M, 4096, 128)
        quiet = H._pressure(b"some avg10=0.00 avg60=0.00 avg300=0.00 total=0\n"
                            b"full avg10=0.00 avg60=0.00 avg300=0.00 total=0\n")
        p = (quiet, H._events(PressureTests.EVENTS))
        levels = (H.Level(1024*M, 4096*M, 2048*M),)
        stall = dict(quiet)
        stall[b"some"] = (0, 0, 0, 1)
        busy = H._pressure(PressureTests.PSI)
        for a, b in ((quiet, stall), (busy, busy), (stall, quiet)):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_HOST_PRESSURE"):
                H._review_high(c, levels, levels, 8192, p, p, a, b)


    def test_reviewed_range_uses_charge_rounding_host_and_ancestor(self):
        c = H.HighChange((b"12", b"0:1"), ((1, 2), (1, 3)), 4096*M,
                         2048*M, 2560*M, 4096, 128)
        quiet = H._pressure(b"some avg10=0.00 avg60=0.00 avg300=0.00 total=0\n"
                            b"full avg10=0.00 avg60=0.00 avg300=0.00 total=0\n")
        p = (quiet, H._events(PressureTests.EVENTS))
        first = (H.Level(1024*M, 4096*M, 3072*M),
                 H.Level(1024*M+1, 4096*M, 2048*M))
        second = (H.Level(1280*M+2, 4096*M, 3072*M),
                  H.Level(1280*M+2, 4096*M, 2048*M))
        for a, b in ((first, second), (second, first)):
            for host, upper in ((6144, 2815), (5888, 2815), (5632, 2560)):
                result = H._review_high(c, a, b, host, p, p, quiet, quiet)
                self.assertEqual(result["reviewed_min_effective_high_mib"], 1409)
                self.assertEqual(result["reviewed_max_effective_high_mib"], upper)
                self.assertTrue(result["range_is_sampled_reference_only"])
                self.assertFalse(result["controller_written"])

    def test_restoration_rechecks_original_scope_current_limit_and_pressure(self):
        with tempfile.TemporaryDirectory() as root:
            leaf = Path(root)
            quiet = (b"some avg10=0.00 avg60=0.00 avg300=0.00 total=0\n"
                     b"full avg10=0.00 avg60=0.00 avg300=0.00 total=0\n")
            for name, value in (("memory.current", str(512*M).encode()),
                                ("memory.max", str(4096*M).encode()),
                                ("memory.high", str(3072*M).encode()),
                                ("memory.pressure", quiet),
                                ("memory.events", PressureTests.EVENTS)):
                (leaf/name).write_bytes(value)
            mount = (b"12", b"0:1")
            ids = ((leaf.stat().st_dev, leaf.stat().st_ino),)
            change = H.HighChange(mount, ids, 4096*M, 2048*M, 3072*M, 4096, 128)
            with patch.object(H.I5, "_open_group",
                              side_effect=lambda _: os.open(root, os.O_RDONLY | os.O_DIRECTORY)), \
                 patch.object(H.I5, "_mount", return_value=mount), \
                 patch.object(H, "_host_memory_available_mib", return_value=8192), \
                 patch.object(H, "_host_pressure", return_value=H._pressure(quiet)):
                restored = H.review_restore_high("/fixture", change)
                self.assertEqual(restored["high_change_review"]["direction"], "contract")
                self.assertEqual(restored["high_change_review"]["target_high"], 2048*M)
                self.assertFalse(restored["restoration_reference"]["restoration_applied"])
                self.assertFalse(restored["restoration_reference"]["original_application_verified"])
                self.assertEqual(restored["restoration_reference"]["released_memory_credit_bytes"], 0)
                self.assertFalse(restored["permission_granted"])
                self.assertEqual((leaf/"memory.high").read_text(), str(3072*M))
                (leaf/"memory.current").write_text(str(2048*M))
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_BELOW_CHARGE_MARGIN"):
                    H.review_restore_high("/fixture", change)
                (leaf/"memory.current").write_text(str(512*M))
                (leaf/"memory.high").write_text(str(2560*M))
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_STALE"):
                    H.review_restore_high("/fixture", change)
                (leaf/"memory.high").write_text(str(3072*M))
                (leaf/"memory.pressure").write_bytes(PressureTests.PSI)
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_PRESSURE"):
                    H.review_restore_high("/fixture", change)
                (leaf/"memory.pressure").write_bytes(quiet)
                from dataclasses import replace
                with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_SCOPE_MISMATCH"):
                    H.review_restore_high("/fixture", replace(change, identities=((1, 999),)))

    def test_restoration_preserves_unlimited_representation_and_rechecks_growth(self):
        change = H.HighChange((b"12", b"0:1"), ((1, 2),), 4096*M,
                              "unlimited", 2048*M, 4096, 128)
        with patch.object(H, "observe", return_value={}) as observe:
            result = H.review_restore_high("/fixture", change)
            inverse = observe.call_args.kwargs["high_change"]
            self.assertEqual(inverse.expected_high, 2048*M)
            self.assertEqual(inverse.target_high, "unlimited")
            self.assertEqual(inverse.expected_hard, 4096*M)
            self.assertEqual(inverse.mount, change.mount)
            self.assertEqual(inverse.identities, change.identities)
            self.assertEqual(inverse.reserve_mib, change.reserve_mib)
            self.assertEqual(inverse.charge_margin_mib, change.charge_margin_mib)
            self.assertTrue(observe.call_args.kwargs["pressure"])
            self.assertEqual(result["restoration_reference"]["original_high_to_restore"], "unlimited")
        with self.assertRaisesRegex(H.I5.CgroupRefusal, "INVALID_HIGH_CHANGE"):
            H.review_restore_high("/fixture", None)


class DemandThresholdTests(unittest.TestCase):
    def args(self, **changes):
        args = dict(mount=(b"12", b"0:1"), identities=((1, 2),),
                    expected_hard=4096*M, expected_high=1024*M,
                    required_total_charge_bytes=1500*M+1,
                    reserve_mib=4096, charge_margin_mib=128)
        args.update(changes)
        return args

    def test_rounds_up_total_demand_and_preserves_exact_restore_target(self):
        with patch.object(H, "observe", return_value={}) as observe:
            change, result = H.review_high_demand("/fixture", **self.args())
            self.assertEqual(change.target_high, 1629*M)
            self.assertEqual(change.expected_high, 1024*M)
            observe.assert_called_once_with("/fixture", pressure=True, high_change=change)
            evidence = result["demand_threshold_reference"]
            self.assertEqual(evidence["required_total_charge_bytes"], 1500*M+1)
            self.assertEqual(evidence["derived_target_high_bytes"], 1629*M)
            self.assertFalse(evidence["independent_demand_verified"])
            self.assertFalse(evidence["controller_written"])
            self.assertFalse(evidence["physical_resources_released"])
            observe.reset_mock()
            H.review_restore_high("/fixture", change)
            inverse = observe.call_args.kwargs["high_change"]
            self.assertEqual(inverse.expected_high, 1629*M)
            self.assertEqual(inverse.target_high, 1024*M)

    def test_no_fallback_for_unknown_excess_or_unchanged_demand(self):
        cases = (
            (dict(required_total_charge_bytes=None), "INVALID_TOTAL_CHARGE_DEMAND"),
            (dict(required_total_charge_bytes=True), "INVALID_TOTAL_CHARGE_DEMAND"),
            (dict(required_total_charge_bytes=0), "INVALID_TOTAL_CHARGE_DEMAND"),
            (dict(charge_margin_mib=0), "INVALID_TOTAL_CHARGE_DEMAND"),
            (dict(expected_hard="unlimited"), "INVALID_TOTAL_CHARGE_DEMAND"),
            (dict(required_total_charge_bytes=4096*M), "HIGH_DEMAND_ABOVE_FIXED_HARD_CAP"),
            (dict(required_total_charge_bytes=896*M), "HIGH_DEMAND_NO_CHANGE"),
            (dict(expected_high="unlimited", required_total_charge_bytes=3968*M),
             "HIGH_DEMAND_NO_CHANGE"),
        )
        with patch.object(H, "observe") as observe:
            for changes, reason in cases:
                with self.subTest(changes=changes):
                    with self.assertRaisesRegex(H.I5.CgroupRefusal, reason):
                        H.review_high_demand("/fixture", **self.args(**changes))
            observe.assert_not_called()

    def test_existing_review_refusal_propagates_without_retargeting(self):
        with patch.object(H, "observe", side_effect=H.I5.CgroupRefusal(
                "HIGH_CHANGE_STALE")) as observe:
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "HIGH_CHANGE_STALE"):
                H.review_high_demand("/fixture", **self.args())
            self.assertEqual(observe.call_count, 1)
            self.assertEqual(observe.call_args.kwargs["high_change"].target_high, 1629*M)
