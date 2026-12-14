"""Combined mixed candidate: verify call ordering and stop-on-refusal."""
import unittest
from dataclasses import replace
from unittest.mock import patch, Mock
from test_spirit_envelope_s4 import EnvelopeTests
from resource_governor_p1 import ResourceBudget
from heart_drm_client_h4b import DeviceSnapshot
from h14d_resource_witness import Hold
import spirit_mixed_integration as M
import spirit_selected_render_s1 as R


class MixedIntegrationTests(unittest.TestCase):
    def setUp(self):
        f=EnvelopeTests()
        f.setUp()
        d=DeviceSnapshot(b"boot",(2,3),128,10,20,4096*1024**2,0)
        self.resource=replace(f.e,selected_device=d,vram_reserve_bytes=256*1024**2,
                              budget=ResourceBudget("heart",6144,512,2))
        self.pin=R.RenderNodePin(d,(d.boot,d.device,226,128),7,(2,3,4))
        self.args=dict(original_attempt=f.attempt,original=object(),trial=object(),
                       parent_sample=None,baseline=None,outer_sample=None,inner_sample=None,
                       pin=self.pin,uid=1000,gid=1000,host_net_fd=8,host_mount_fd=9,
                       root_fd=10,runtime_fd=11,models_fd=12,source_fd=13)

    def test_mixed_prefix_order_and_no_grant(self):
        trace=Mock()
        trace.prefix.return_value={"device_status":"SELECTED_RENDER_POLICY_OBSERVED",
                                   "permission_granted":False}
        with patch.object(M.isolation,"verify_gated_isolation",trace.gate), \
             patch.object(M.isolation,"verify_immutable_inputs",trace.inputs), \
             patch.object(M.isolation,"verify_selected_render_root",trace.root), \
             patch.object(M.envelope,"verify_prefix",trace.prefix), \
             patch.object(M.isolation,"_live",trace.live):
            self.assertFalse(M.verify_mixed_prefix(self.resource,**self.args)["permission_granted"])
            self.assertEqual([c[0] for c in trace.mock_calls],
                             ["gate","inputs","root","prefix","live"])
            trace.reset_mock()
            trace.root.side_effect=Hold("ROOT_HOLD")
            with self.assertRaises(Hold):
                M.verify_mixed_prefix(self.resource,**self.args)
            trace.prefix.assert_not_called()

    def test_payload_dac_not_reached_on_bundle_refusal(self):
        trace=Mock()
        args=dict(actual_environment={},original_cpu_environment={},uid=1000,gid=1000,
                  render_minor=128,original_node=(2,3,4),deadline_ns=100)
        with patch.object(M.vulkan,"_deadline",trace.deadline), \
             patch.object(M.vulkan,"verify_provider_environment",trace.environment), \
             patch.object(M.vulkan,"verify_staged_bundle",trace.bundle), \
             patch.object(M.vulkan,"verify_device_dac",trace.dac):
            M.verify_mixed_payload_inputs((),**args)
            self.assertEqual([c[0] for c in trace.mock_calls],
                             ["deadline","environment","bundle","dac","deadline"])
            trace.reset_mock()
            trace.bundle.side_effect=Hold("BUNDLE_HOLD")
            with self.assertRaises(Hold):
                M.verify_mixed_payload_inputs((),**args)
            trace.dac.assert_not_called()


if __name__=="__main__":
    unittest.main()
