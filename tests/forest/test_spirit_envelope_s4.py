"""Offline S4 envelope contract regression tests."""
from dataclasses import replace
import unittest
from unittest.mock import patch
from test_heart_dispatch_reference_h1 import fixture
from test_heart_resource_custody_h2 import reference
import test_h14d_resource_witness as fixtures
from resource_governor_p1 import ResourceBudget
from heart_drm_client_h4b import DeviceSnapshot
import spirit_envelope_s4 as S
import h14d_resource_witness as H


class EnvelopeTests(unittest.TestCase):
    def setUp(self):
        self.attempt = reference(fixture())
        self.e = S.Envelope(self.attempt, ResourceBudget("heart",6144,0,2),
                            (0,1), H.QUOTA,0,H.TASK_CAP,H.HOST_MARGIN_MIB,None,0,False)
        self.f=fixtures.ResourceWitnessTests()
        self.f.setUp()

    def test_unsupported_envelopes_fail_closed(self):
        for args in (dict(require_hard_vram=True),dict(swap_max_bytes=1),
                     dict(tasks_max=H.TASK_CAP+1),dict(host_reserve_mib=0),
                     dict(budget=ResourceBudget("heart",1024,0,2)),
                     dict(budget=ResourceBudget("heart",6144,None,2)),
                     dict(budget=ResourceBudget("heart",6144,256,2))):
            with self.subTest(args=args),self.assertRaises(H.Hold):
                replace(self.e,**args)

    def test_mixed_selected_device_requires_explicit_budget_and_reserve(self):
        d=DeviceSnapshot(b"boot",(2,3),128,10,20,4096*S.MIB,0)
        e=replace(self.e, selected_device=d, vram_reserve_bytes=256*S.MIB,
                  budget=ResourceBudget("heart",6144,512,2))
        self.assertEqual(e.selected_device,d)
        for args in (dict(vram_reserve_bytes=0),dict(require_hard_vram=True),
                     dict(budget=ResourceBudget("heart",6144,4096,2))):
            with self.assertRaises(H.Hold):
                replace(e,**args)

    def test_readback_checks_exact_leaf_and_original_ancestry(self):
        sample=self.f.active
        expected=tuple(l.identity for l in sample.levels)
        self.assertEqual(S._leaf_readback(self.e,sample,expected,H.HOSTED_PROFILE),
                         self.f.child)
        for bad in (replace(sample,swap_max=1),self.f.changed(hard=H.CAP+1),
                    self.f.changed(quota=(100000,100000)),
                    self.f.changed(cpus=((0,2),)), self.f.changed(pids_max=129)):
            with self.assertRaises(H.Hold):
                S._leaf_readback(self.e,bad,expected,H.HOSTED_PROFILE)
        with self.assertRaises(H.Hold):
            S._leaf_readback(self.e,sample,((1,10),(1,99)),H.HOSTED_PROFILE)

    def test_mismatched_attempt_refuses_before_observation(self):
        with patch.object(S.isolation,"_live") as live:
            with self.assertRaises(H.Hold):
                S.verify_prefix(self.e,original_attempt=replace(self.attempt,attempt_id="other"),
                                original=None,trial=None,parent_sample=None,baseline=None,
                                outer_sample=None,inner_sample=None)
            live.assert_not_called()


if __name__ == "__main__":
    unittest.main()
