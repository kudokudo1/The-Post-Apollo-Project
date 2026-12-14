"""Fixed-public offline fixtures; never load these words as BPF."""
from dataclasses import replace
import struct
import unittest

from heart_drm_client_h4b import DeviceSnapshot
from cgroup_observation_i5 import CgroupRefusal
from h14d_resource_witness import Hold
import h14d_gated_isolation as cpu
import spirit_selected_render_s1 as spirit


def fixture(pairs):
    words = [(0x61, 0x12, 0, 0), (0x54, 2, 0, 65535),
             (0x61, 0x13, 0, 0), (0x74, 3, 0, 16),
             (0x61, 0x14, 4, 0), (0x61, 0x15, 8, 0)]
    for i, (major, minor) in enumerate(pairs):
        words.extend(((0xbc, 0x31, 0, 0), (0x54, 1, 0, 6),
                      (0x5d, 0x31, 4, 0), (0x55, 2, 3, 2),
                      (0x55, 4, 2, major), (0x55, 5, 1, minor),
                      (0x05, 0, 7*(len(pairs)-i-1)+2, 0)))
    words.extend(((0xb7, 0, 0, 0), (0x05, 0, 1, 0),
                  (0xb7, 0, 0, 1), (0x95, 0, 0, 0)))
    return words


def pack(words):
    return b"".join(struct.pack("<BBhi", *w) for w in words)


class SelectedRenderTests(unittest.TestCase):
    def setUp(self):
        self.a = DeviceSnapshot(b"fixture-boot", (2, 3), 128, 10, 20, 4096, 8)
        self.b = replace(self.a, started_ns=21, ended_ns=30)
        self.cpu = [(1, m) for m in (3, 5, 7, 8, 9)]

    def verify(self, words):
        return spirit.verify_selected_render_program(pack(words), self.a, self.b)

    def test_selected_rule_every_position(self):
        for pos in range(6):
            with self.subTest(pos=pos):
                pairs = self.cpu.copy()
                pairs.insert(pos, (226, 128))
                self.assertEqual(self.verify(fixture(pairs)),
                                 (b"fixture-boot", (2, 3), 226, 128))

    def test_original_cpu_policy_still_refuses_gpu(self):
        cpu._verify_headless_device_program(pack(fixture(self.cpu)))
        with self.assertRaises(Hold):
            cpu._verify_headless_device_program(pack(fixture(self.cpu+[(226,128)])))

    def test_wrong_extra_or_missing_device_refuses(self):
        for pairs in (self.cpu, self.cpu+[(226,129)], self.cpu+[(226,0)],
                      self.cpu+[(235,0)], self.cpu+[(226,128),(226,129)],
                      self.cpu[:-1]+[(226,128),(226,128)],
                      self.cpu[:-1]+[(1,3),(226,128)]):
            with self.subTest(pairs=pairs), self.assertRaises(Hold):
                self.verify(fixture(pairs))

    def test_modified_policy_refuses(self):
        valid = fixture(self.cpu+[(226,128)])
        # Broaden access, switch type, skip check, change default, alter jump.
        for index, value in ((42, (0x54,1,0,7)), (44,(0x55,2,3,1)),
                             (45,(0x55,4,0,226)), (48,(0xb7,0,0,1)),
                             (12,(0x05,0,36,0)), (47,(0x05,0,3,0))):
            changed = valid.copy()
            changed[index] = value
            with self.subTest(index=index), self.assertRaises(Hold):
                self.verify(changed)

    def test_identity_and_window_refuse(self):
        for current in (replace(self.b, boot=b"other"), replace(self.b, device=(2,4)),
                        replace(self.b, render_minor=129), replace(self.b,total_bytes=8192),
                        replace(self.b,started_ns=19),
                        replace(self.b,started_ns=1_000_000_020,ended_ns=1_000_000_030)):
            with self.subTest(current=current), self.assertRaises(Hold):
                spirit.selected_render_identity(self.a, current)
        with self.assertRaises(CgroupRefusal):
            spirit.selected_render_identity(replace(self.a, render_minor=0), self.b)


if __name__ == "__main__":
    unittest.main()
