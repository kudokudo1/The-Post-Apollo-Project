from dataclasses import replace
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts" / "forest"))
import heart_drm_client_h4b as H

BASE = b"drm-driver:\tamdgpu\ndrm-pdev:\t0000:03:00.0\ndrm-client-id:\t42\n"


class DrmTests(unittest.TestCase):
    def test_standard_and_legacy_alias(self):
        for tail in (b"drm-resident-vram: 2 MiB\n",
                     b"drm-memory-vram: 2048 KiB\n",
                     b"drm-resident-vram: 2097152\ndrm-memory-vram: 2 MiB\n"):
            self.assertEqual(H._parse(BASE+tail), H.Client(b"0000:03:00.0", 42, 2097152))

    def test_wrong_driver_and_missing_identity(self):
        for raw in (BASE.replace(b"amdgpu", b"i915"),
                    BASE.replace(b"0000:03:00.0", b"../../etc"),
                    BASE.replace(b"drm-client-id:\t42\n", b""),
                    BASE.replace(b"0000:03:00.0", b"0000:03:20.0")):
            with self.assertRaises(H.I5.CgroupRefusal):
                H._parse(raw+b"drm-resident-vram: 1 KiB")

    def test_missing_resident_is_not_zero(self):
        with self.assertRaisesRegex(H.I5.CgroupRefusal, "DRM_RESIDENCY_UNAVAILABLE"):
            H._parse(BASE+b"drm-total-vram: 2 MiB\n")
        self.assertEqual(H._parse(BASE+b"drm-resident-vram: 0 KiB").resident, 0)

    def test_invalid_or_duplicate_values(self):
        for tail in (b"drm-resident-vram: -1 KiB",
                     b"drm-resident-vram: 1 MB",
                     b"drm-resident-vram: 9999999999999999999 MiB",
                     b"drm-resident-vram: 1 KiB\ndrm-resident-vram: 1 KiB",
                     b"drm-resident-vram: 1 KiB\ndrm-memory-vram: 2 KiB"):
            with self.assertRaises(H.I5.CgroupRefusal):
                H._parse(BASE+tail)

    def test_summary_keeps_device_and_client_separate(self):
        a = H.Client(b"0000:03:00.0", 42, 100)
        b = replace(a, resident=200)
        result = H._summary(a, b, (1000, 600), (1000, 700))
        self.assertEqual(result["client_resident_vram_sampled_max_bytes"], 200)
        self.assertEqual(result["device_headroom_hint_bytes"], 300)
        self.assertEqual(result["selected_drm_client_count"], 1)

    def test_changed_client_and_invalid_device_counters(self):
        a = H.Client(b"0000:03:00.0", 42, 100)
        for b in (replace(a, client_id=43), replace(a, bdf=b"0000:04:00.0")):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "DRM_CLIENT_REFERENCE_CHANGED"):
                H._summary(a, b, (1000, 500), (1000, 500))
        for d1, d2 in (((1000, 500), (2000, 600)), ((1000, 500), (1000, 1001)),
                       ((0, 0), (0, 0))):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "DRM_DEVICE_COUNTER_CHANGED_OR_INVALID"):
                H._summary(a, a, d1, d2)

    def test_real_counter_reads_and_fdinfo_fixture(self):
        with tempfile.TemporaryDirectory() as root:
            p = Path(root)
            (p/"fdinfo").mkdir()
            (p/"fdinfo"/"7").write_bytes(BASE+b"drm-resident-vram: 2 KiB\n")
            (p/"mem_info_vram_total").write_text("4096\n")
            (p/"mem_info_vram_used").write_text("2048\n")
            fd = os.open(root, os.O_RDONLY|os.O_DIRECTORY)
            try:
                self.assertEqual(H._client(fd, 7).resident, 2048)
                self.assertEqual(H._sample_device(fd), (4096, 2048))
                (p/"mem_info_vram_used").unlink()
                (p/"mem_info_vram_used").symlink_to(p/"mem_info_vram_total")
                with self.assertRaises(OSError):
                    H._sample_device(fd)
            finally:
                os.close(fd)

    def test_explicit_selection_validation(self):
        for value in (-1, True, H.MAX_FD+1):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "INVALID_DRM_FD_SELECTION"):
                H.observe("/fixture", 123, value)
        with self.assertRaises(H.I6.MembershipRefusal):
            H.observe("/fixture", 0, 7)

    def test_real_proc_non_drm_fd_refusal(self):
        fd = os.open("/proc/self", os.O_RDONLY|os.O_DIRECTORY)
        try:
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "NOT_DRM_DEVICE"):
                H._fd_reference(fd, fd)
        finally:
            os.close(fd)

    def test_observation_composition_and_scope_refusal(self):
        # Real directory handles; synthetic GPU/process identity adapters.
        with tempfile.TemporaryDirectory() as root:
            p = Path(root)
            proc = p/"proc"
            group = p/"group"
            device = p/"device"
            for path in (proc, group, device):
                path.mkdir()
            (proc/"fdinfo").mkdir()
            (proc/"fdinfo"/"7").write_bytes(BASE+b"drm-resident-vram: 2 KiB\n")
            (device/"mem_info_vram_total").write_text("4096\n")
            (device/"mem_info_vram_used").write_text("2048\n")
            original_open = os.open
            def opening(path, flags, *args, **kwargs):
                return original_open(str(proc) if path == "/proc/123" else path,
                                     flags, *args, **kwargs)
            deviceid = H._device_identity(device)
            with patch.object(H.os, "open", side_effect=opening), \
                 patch.object(H.I5, "_open_group", side_effect=lambda _: original_open(group, H._DIR)), \
                 patch.object(H.I5, "_mount", return_value=("mount", "device")), \
                 patch.object(H.I6, "_boot", return_value=b"boot"), \
                 patch.object(H.I6, "_member", return_value="member"), \
                 patch.object(H, "_fd_reference", return_value=(1, 2, os.makedev(226, 128))), \
                 patch.object(H, "_device_path", return_value=str(device)), \
                 patch.object(H, "_link_identity", return_value=deviceid):
                result = H.observe("/fixture", 123, 7)
                self.assertEqual(result["device_headroom_hint_bytes"], 2048)
                for key in ("provider_runtime_instance_verified", "model_binding_verified",
                            "all_clients_observed", "physical_vram_deduplicated",
                            "ollama_device_mapping_verified", "allocatable_vram_established",
                            "safe_to_start_inference", "permission_granted", "production_authority"):
                    self.assertIs(result[key], False)
                self.assertNotIn("0000:03:00.0", str(result))
                self.assertNotIn(root, str(result))
                now = H.time.monotonic_ns()
                expected = H.DeviceSnapshot(b"boot", deviceid, 128,
                                            now-200, now-100, 4096, 2048)
                with patch.object(H, "_render_device", return_value=str(device)), \
                     patch.object(H, "_driver_identity", return_value=(1, 2)):
                    matched = H.observe("/fixture", 123, 7, expected_device=expected)
                    self.assertTrue(matched["selected_preload_device_matched"])
                    self.assertFalse(matched["ollama_device_mapping_verified"])
                    for changed in (replace(expected, boot=b"another"),
                                    replace(expected, device=(999, 999)),
                                    replace(expected, render_minor=129),
                                    replace(expected, total_bytes=8192),
                                    replace(expected, started_ns=now+1_000_000_000,
                                            ended_ns=now+1_000_000_100)):
                        with self.subTest(changed=changed), self.assertRaisesRegex(
                                H.I5.CgroupRefusal, "SELECTED_DEVICE_CHANGED"):
                            H.observe("/fixture", 123, 7, expected_device=changed)
                self.assertFalse(result["selected_preload_device_matched"])
                with patch.object(H, "_link_identity", return_value=(0, 0)):
                    with self.assertRaisesRegex(H.I5.CgroupRefusal, "DRM_PCI_REFERENCE_MISMATCH"):
                        H.observe("/fixture", 123, 7)
                with patch.object(H.I6, "_member", side_effect=["member", "changed"]):
                    with self.assertRaisesRegex(H.I5.CgroupRefusal, "DRM_SCOPE_CHANGED"):
                        H.observe("/fixture", 123, 7)


class PreloadDeviceTests(unittest.TestCase):
    def snapshot(self, **kwargs):
        return replace(H.DeviceSnapshot(b"boot", (1, 2), 128, 100, 200,
                                        4096, 1024), **kwargs)

    def test_preload_actual_counter_reads_without_process(self):
        with tempfile.TemporaryDirectory() as root:
            p = Path(root)
            (p/"mem_info_vram_total").write_text("4096\n")
            (p/"mem_info_vram_used").write_text("1024\n")
            with patch.object(H, "_render_device", return_value=root), \
                 patch.object(H, "_driver_identity", return_value=(1, 2)), \
                 patch.object(H.I6, "_boot", return_value=b"boot"):
                observed = H.observe_device(128)
                self.assertEqual(observed.total_bytes, 4096)
                self.assertEqual(observed.used_max_bytes, 1024)
                with patch.object(H, "_driver_identity", side_effect=[(1, 2), (1, 3)]):
                    with self.assertRaisesRegex(H.I5.CgroupRefusal, "DRM_SCOPE_CHANGED"):
                        H.observe_device(128)

    def test_budget_reserve_and_worst_observed_usage(self):
        original = self.snapshot(used_max_bytes=2048)
        current = self.snapshot(started_ns=300, ended_ns=400)
        result = H.evaluate_device_budget(original, current, demand_bytes=1536,
                                          reserve_bytes=512, now_ns=500)
        self.assertEqual(result["status"], "CANDIDATE_FIT")
        self.assertEqual(result["headroom_after_reserve_hint_bytes"], 1536)
        for key in ("resource_reserved", "allocatable_vram_established",
                    "resource_budget_enforced", "permission_granted",
                    "safe_to_start_inference"):
            self.assertIs(result[key], False)
        self.assertEqual(H.evaluate_device_budget(original, current, demand_bytes=1537,
                         reserve_bytes=512, now_ns=500)["status"], "INSUFFICIENT")

    def test_budget_refuses_identity_staleness_and_unknown_demand(self):
        original = self.snapshot()
        current = self.snapshot(started_ns=300, ended_ns=400)
        for bad in (replace(current, boot=b"other"),
                    replace(current, device=(1, 3)), replace(current, render_minor=129),
                    replace(current, total_bytes=8192), replace(current, started_ns=150),
                    replace(current, used_max_bytes=4097)):
            with self.subTest(bad=bad), self.assertRaises(H.I5.CgroupRefusal):
                H.evaluate_device_budget(original, bad, demand_bytes=1,
                                         reserve_bytes=1, now_ns=500)
        for demand, reserve, now in ((0, 1, 500), (1, 0, 500), (True, 1, 500),
                                      (1, 1, 1_000_000_101)):
            with self.assertRaises(H.I5.CgroupRefusal):
                H.evaluate_device_budget(original, current, demand_bytes=demand,
                                         reserve_bytes=reserve, now_ns=now)

    def test_render_selection_refuses_invalid_before_io(self):
        for minor in (0, 127, 256, True, "128"):
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "INVALID_RENDER_MINOR"):
                H.observe_device(minor)


    def test_selected_mapping_rejects_invalid_snapshot_before_observation(self):
        with patch.object(H.I5, "_parts") as parts:
            with self.assertRaisesRegex(H.I5.CgroupRefusal, "INVALID_DEVICE_SNAPSHOT"):
                H.observe("/fixture", 123, 7, expected_device=self.snapshot(total_bytes=0))
            parts.assert_not_called()


    def test_preload_capacity_conservative_joint_observation(self):
        import performance_snapshot_p0 as P
        import heart_memory_headroom_h3 as M
        first = self.snapshot(used_max_bytes=2048)
        second = self.snapshot(started_ns=300, ended_ns=400, used_max_bytes=1024)
        quiet = {b"some": (0,0,0,100), b"full": (0,0,0,20)}
        busy = dict(quiet)
        busy[b"some"] = (0,0,0,105)
        with patch.object(H.time, "monotonic_ns", side_effect=[50,500]), \
             patch.object(H, "observe_device", side_effect=[first,second]) as observe, \
             patch.object(P, "_host_memory_available_mib", side_effect=[9000,8000]), \
             patch.object(M, "_host_pressure", side_effect=[quiet,busy]):
            result = H.observe_preload_capacity(128)
        self.assertEqual(observe.call_count, 2)
        self.assertEqual(result["host_available_mib_sampled_min"], 8000)
        self.assertEqual(result["device_headroom_hint_bytes"], 2048)
        self.assertEqual(result["host_memory_stall_delta_us"]["some"], 5)
        self.assertTrue(result["host_memory_pressure_observed"])
        self.assertFalse(result["safe_to_start_inference"])
        self.assertFalse(result["host_allocatable_capacity_established"])

    def test_preload_capacity_refuses_changed_device_missing_host_or_stale(self):
        import performance_snapshot_p0 as P
        import heart_memory_headroom_h3 as M
        a = self.snapshot()
        b = self.snapshot(started_ns=300, ended_ns=400)
        quiet = {b"some": (0,0,0,0), b"full": (0,0,0,0)}
        for other, host, end, reason in (
                (replace(b, device=(1,3)), 8000, 500, "DRM_SCOPE_CHANGED"),
                (b, None, 500, "HOST_CAPACITY_OBSERVATION_UNAVAILABLE"),
                (b, 8000, 1_000_000_100, "HOST_CAPACITY_OBSERVATION_UNAVAILABLE"),
                (replace(b, started_ns=150), 8000, 500, "DEVICE_BUDGET_STALE")):
            with self.subTest(reason=reason), \
                 patch.object(H.time, "monotonic_ns", side_effect=[50,end]), \
                 patch.object(H, "observe_device", side_effect=[a,other]), \
                 patch.object(P, "_host_memory_available_mib", return_value=host), \
                 patch.object(M, "_host_pressure", return_value=quiet), \
                 self.assertRaisesRegex(H.I5.CgroupRefusal, reason):
                H.observe_preload_capacity(128)
