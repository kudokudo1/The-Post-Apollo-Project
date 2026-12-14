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




class RenderNodeTests(unittest.TestCase):
    def setUp(self):
        import os
        import stat
        from types import SimpleNamespace
        self.a = DeviceSnapshot(b"fixture", (2,3), 128, 10, 20, 4096, 8)
        self.identity = (b"fixture", (2,3), 226, 128)
        self.node = SimpleNamespace(st_mode=stat.S_IFCHR | 0o660,
                                    st_dev=4, st_ino=5,
                                    st_rdev=os.makedev(226,128))
        self.pin = spirit.RenderNodePin(self.a, self.identity, 17,
                                       (4,5,self.node.st_rdev))

    def test_node_identity_requires_character_device_and_exact_minor(self):
        import os
        import stat
        from types import SimpleNamespace
        self.assertEqual(spirit._node_reference(self.node,self.identity),self.pin.node)
        for mode, major, minor in ((stat.S_IFREG,226,128),(stat.S_IFLNK,226,128),
                                   (stat.S_IFCHR,226,129),(stat.S_IFCHR,235,0)):
            wrong = SimpleNamespace(st_mode=mode,st_dev=4,st_ino=5,
                                    st_rdev=os.makedev(major,minor))
            with self.subTest(major=major,minor=minor), self.assertRaises(Hold):
                spirit._node_reference(wrong,self.identity)

    def test_exact_isolated_view(self):
        from unittest.mock import patch
        from types import SimpleNamespace
        with patch.object(spirit,"_recheck_pin"), \
             patch.object(spirit.os,"listdir",return_value=["renderD128"]) as listing, \
             patch.object(spirit.os,"stat",return_value=self.node) as info:
            spirit.verify_isolated_render_view(self.pin, 19)
            info.assert_called_once_with("renderD128",dir_fd=19,follow_symlinks=False)
            listing.return_value=["renderD128","renderD129"]
            with self.assertRaises(Hold):
                spirit.verify_isolated_render_view(self.pin,19)
            listing.return_value=["renderD128"]
            info.return_value=SimpleNamespace(**{**vars(self.node),"st_ino":9})
            with self.assertRaises(Hold):
                spirit.verify_isolated_render_view(self.pin,19)

    def test_pin_rechecks_and_closes_metadata_handle(self):
        import os
        from unittest.mock import patch
        b=replace(self.a,started_ns=21,ended_ns=30)
        with patch.object(spirit.heart,"observe_device",return_value=b), \
             patch.object(spirit.time,"monotonic_ns",return_value=31), \
             patch.object(spirit,"_recheck_pin") as recheck, \
             patch.object(spirit.os,"open",return_value=17) as op, \
             patch.object(spirit.os,"fstat",return_value=self.node), \
             patch.object(spirit.os,"stat",return_value=self.node), \
             patch.object(spirit.os,"close") as close:
            with spirit.pin_selected_render_node(self.a,19) as pin:
                self.assertEqual(pin,self.pin)
                close.assert_not_called()
            op.assert_called_once_with("renderD128",os.O_PATH|os.O_NOFOLLOW|os.O_CLOEXEC,
                                       dir_fd=19)
            close.assert_called_once_with(17)
            recheck.assert_called_once_with(self.pin)

    def test_pin_identity_drift(self):
        from unittest.mock import patch
        with patch.object(spirit.os,"fstat",return_value=self.node), \
             patch.object(spirit.heart.I6,"_boot",return_value=b"fixture"), \
             patch.object(spirit.heart,"_device_identity",return_value=(2,4)):
            with self.assertRaises(Hold):
                spirit._recheck_pin(self.pin)

    def test_descriptor_requires_actual_rw_and_same_original_node(self):
        import os
        from unittest.mock import patch
        from types import SimpleNamespace
        with patch.object(spirit,"_recheck_pin"), \
             patch.object(spirit.os,"open",side_effect=[20,21,20,21,20,21]), \
             patch.object(spirit.os,"close"), \
             patch.object(spirit.os,"stat",return_value=self.node) as info, \
             patch.object(cpu,"_fd_flags",return_value=os.O_RDWR) as flags:
            spirit.verify_original_render_descriptor(self.pin,19,8)
            flags.return_value=os.O_PATH
            with self.assertRaises(Hold):
                spirit.verify_original_render_descriptor(self.pin,19,8)
            flags.return_value=os.O_RDWR
            info.return_value=SimpleNamespace(**{**vars(self.node),"st_ino":9})
            with self.assertRaises(Hold):
                spirit.verify_original_render_descriptor(self.pin,19,8)




class AcceleratorMemberTests(unittest.TestCase):
    def setUp(self):
        from types import SimpleNamespace
        self.member = SimpleNamespace(membership=("scope",), executable_identity=(3,4),
                                      directory_identity=(5,6))
        self.ref = spirit.AcceleratorMember(20, 10, 7, 8, (3,4), self.member)

    def test_member_requires_original_parent_exact_scope_and_executable(self):
        from unittest.mock import patch
        from types import SimpleNamespace
        with patch.object(cpu,"_read_at",return_value=b"PPid: 10\n"), \
             patch.object(cpu,"_credentials"), \
             patch.object(spirit.heart.I6,"_member",return_value=self.member) as snapshot:
            self.assertEqual(spirit._member_snapshot(7,20,10,("scope",),100,100,(3,4)),
                             self.member)
            with self.assertRaises(Hold):
                spirit._member_snapshot(7,20,11,("scope",),100,100,(3,4))
            with self.assertRaises(Hold):
                spirit._member_snapshot(7,20,10,("scope",),100,100,(3,9))
            snapshot.return_value=SimpleNamespace(membership=("scope","child"),
                                                  executable_identity=(3,4))
            with self.assertRaises(Hold):
                spirit._member_snapshot(7,20,10,("scope",),100,100,(3,4))

    def test_member_recheck_refuses_replacement(self):
        from unittest.mock import patch
        from types import SimpleNamespace
        with patch.object(spirit,"_verify_pidfd"), \
             patch.object(spirit.os,"stat",return_value=SimpleNamespace(st_dev=5,st_ino=6)), \
             patch.object(spirit,"_member_snapshot",return_value=self.member) as snap:
            spirit._recheck_member(self.ref,("scope",),100,100)
            snap.return_value=object()
            with self.assertRaises(Hold):
                spirit._recheck_member(self.ref,("scope",),100,100)

    def test_selected_fd_inventory_refuses_foreign_devices(self):
        import os
        import stat
        from types import SimpleNamespace
        from unittest.mock import patch
        pin=SimpleNamespace(identity=(b"boot",(2,3),226,128))
        devices={"0":(1,3),"1":(1,3),"2":(1,3),"7":(226,128)}
        def device(name, **kwargs):
            return SimpleNamespace(st_mode=stat.S_IFCHR,st_rdev=os.makedev(*devices[name]))
        with patch.object(spirit.os,"open",return_value=19), \
             patch.object(spirit.os,"close"), \
             patch.object(spirit.os,"listdir",side_effect=lambda _:list(devices)), \
             patch.object(spirit.os,"stat",side_effect=device), \
             patch.object(spirit,"verify_original_render_descriptor") as verify:
            self.assertEqual(spirit._selected_member_fds(pin,self.ref),(7,))
            verify.assert_called_once_with(pin,7,7)
            devices["9"]=(226,129)
            with self.assertRaises(Hold):
                spirit._selected_member_fds(pin,self.ref)
            devices["9"]=(235,0)
            with self.assertRaises(Hold):
                spirit._selected_member_fds(pin,self.ref)

    def test_original_observation_requires_runner_descriptor_and_unchanged_policy(self):
        from unittest.mock import patch
        from types import SimpleNamespace
        original=SimpleNamespace(pid=10,inner=SimpleNamespace(parts=("scope",)))
        runner=spirit.AcceleratorMember(30,20,9,11,(3,4),self.member)
        pin=SimpleNamespace(identity=(b"boot",(2,3),226,128))
        with patch.object(cpu,"GatedOriginal",SimpleNamespace), \
             patch.object(spirit.os,"geteuid",return_value=0), \
             patch.object(spirit,"_scope_members"), \
             patch.object(spirit,"_recheck_member"), \
             patch.object(spirit,"_recheck_pin"), \
             patch.object(spirit,"observe_effective_selected_render_policy",return_value=("original",)) as policy, \
             patch.object(spirit,"_selected_member_fds",side_effect=[(),(9,),(),(9,)]) as fds:
            args=dict(provider=self.ref,runner=runner,uid=100,gid=100,
                      device_profile=("original",))
            result=spirit.observe_original_accelerator(original,pin,**args)
            self.assertEqual(result["runner_selected_fd_count"],1)
            self.assertFalse(result["gpu_computation_verified"])
            self.assertFalse(result["permission_granted"])
            fds.side_effect=[(),()]
            with self.assertRaises(Hold):
                spirit.observe_original_accelerator(original,pin,**args)
            policy.return_value=("changed",)
            with self.assertRaises(Hold):
                spirit.observe_original_accelerator(original,pin,**args)




class AcceleratorRetirementTests(unittest.TestCase):
    def setUp(self):
        from types import SimpleNamespace
        self.a = DeviceSnapshot(b"fixture", (2,3), 128, 10, 20, 4096, 8)
        self.pin = SimpleNamespace(identity=(b"fixture",(2,3),226,128),original=self.a)
        self.original = SimpleNamespace(status=-9, final_ns=1000)
        self.trial = object()
        self.identity = ("scope",)
        self.first = replace(self.a, started_ns=51, ended_ns=52, used_max_bytes=20)
        self.second = replace(self.first,started_ns=53,ended_ns=54)
        self.witness = spirit.AcceleratorRetirement(self.original,self.trial,
                                                    self.pin,self.identity,(7,8))

    def test_terminal_observation_never_grants_release(self):
        from unittest.mock import patch
        with patch.object(spirit,"_retirement_scope",return_value=self.identity), \
             patch.object(spirit,"_recheck_pin"), \
             patch.object(spirit.select,"select",side_effect=lambda f,*a:(f,[],[])), \
             patch.object(spirit,"_retirement_empty") as empty, \
             patch.object(spirit,"_retirement_device",return_value=(self.first,self.second)), \
             patch.object(spirit.time,"monotonic_ns",side_effect=[50,60]):
            result=self.witness.observe_terminal()
            self.assertEqual(result["status"],"ORIGINAL_PROCESS_RETIREMENT_OBSERVED")
            self.assertEqual(result["original_child_exit"],-9)
            self.assertTrue(result["device_used_above_original_preload"])
            self.assertFalse(result["physical_vram_release_verified"])
            self.assertFalse(result["accelerator_commitment_release_permitted"])
            self.assertEqual(empty.call_count,2)
            with self.assertRaises(Hold):
                self.witness.observe_terminal()

    def test_live_member_or_unknown_is_sticky_hold(self):
        from unittest.mock import patch
        with patch.object(spirit,"_retirement_scope",return_value=self.identity), \
             patch.object(spirit,"_recheck_pin"), \
             patch.object(spirit.select,"select",return_value=([],[],[])), \
             patch.object(spirit,"_retirement_empty") as empty:
            with self.assertRaisesRegex(Hold,"MEMBER_LIVE"):
                self.witness.observe_terminal()
            empty.assert_not_called()
            with self.assertRaisesRegex(Hold,"SPENT"):
                self.witness.observe_terminal()

    def test_nonempty_or_replaced_scope_refuses(self):
        from unittest.mock import patch
        with patch.object(spirit,"_retirement_scope",return_value=self.identity), \
             patch.object(spirit,"_recheck_pin"), \
             patch.object(spirit.select,"select",side_effect=lambda f,*a:(f,[],[])), \
             patch.object(spirit,"_retirement_empty",side_effect=Hold("NOT_EMPTY")), \
             patch.object(spirit,"_retirement_device") as device:
            with self.assertRaisesRegex(Hold,"NOT_EMPTY"):
                self.witness.observe_terminal()
            device.assert_not_called()
        self.witness = spirit.AcceleratorRetirement(self.original,self.trial,
                                                    self.pin,self.identity,(7,8))
        with patch.object(spirit,"_retirement_scope",return_value=("other",)):
            with self.assertRaisesRegex(Hold,"SCOPE_CHANGED"):
                self.witness.observe_terminal()

    def test_same_device_and_post_terminal_window_required(self):
        from unittest.mock import patch
        with patch.object(spirit.heart,"observe_device",side_effect=[self.first,self.second]), \
             patch.object(spirit.time,"monotonic_ns",return_value=60):
            self.assertEqual(spirit._retirement_device(self.pin,50,1000),
                             (self.first,self.second))
        for first,second,start in (
                (self.first,replace(self.second,render_minor=129),50),
                (self.first,self.second,52),
                (replace(self.first,total_bytes=8192),
                 replace(self.second,total_bytes=8192),50)):
            with patch.object(spirit.heart,"observe_device",side_effect=[first,second]), \
                 patch.object(spirit.time,"monotonic_ns",return_value=60), \
                 self.assertRaises(Hold):
                spirit._retirement_device(self.pin,start,1000)


if __name__ == "__main__":
    unittest.main()
