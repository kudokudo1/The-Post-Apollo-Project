"""Offline parsers and actual R13 benign child's gate FD readback.

No namespace changes, provider, cgroup writes or native admission.
"""
import os
import select
import unittest
from contextlib import ExitStack

from h14d_runtime_gate_r13 import GatedOriginal, _expect
from h14d_resource_witness import Hold
import h14d_gated_isolation as spirit


class IsolationTests(unittest.TestCase):
    def test_credentials_exact_and_refuse(self):
        raw = (b"Uid:\t1001 1001 1001 1001\nGid:\t1002 1002 1002 1002\n"
               b"Groups:\nNoNewPrivs:\t1\nSeccomp:\t2\nThreads:\t1\nTracerPid:\t0\n"
               + b"".join(k + b":\t0000000000000000\n"
                          for k in (b"CapInh", b"CapPrm", b"CapEff", b"CapBnd", b"CapAmb")))
        spirit._credentials(raw, 1001, 1002)
        for old, new in ((b"NoNewPrivs:\t1", b"NoNewPrivs:\t0"),
                         (b"Seccomp:\t2", b"Seccomp:\t0"),
                         (b"Groups:", b"Groups: 27"),
                         (b"CapBnd:\t0000000000000000", b"CapBnd:\t0000000000000001"),
                         (b"Threads:\t1", b"Threads:\t2"),
                         (b"TracerPid:\t0", b"TracerPid:\t123")):
            with self.subTest(field=old), self.assertRaises(Hold):
                spirit._credentials(raw.replace(old, new), 1001, 1002)
        with self.assertRaises(Hold):
            spirit._credentials(raw + b"Uid: 1001 1001 1001 1001\n", 1001, 1002)
        with self.assertRaises(Hold):
            spirit._credentials(raw, 1000, 1002)

    def test_network_requires_only_loopback(self):
        dev = b"Inter-| Receive | Transmit\n face |bytes|bytes\n lo: " + b"0 " * 16 + b"\n"
        route = b"Iface Destination Gateway Flags RefCnt Use Metric Mask MTU Window IRTT\n"
        route6 = b"0 0 0 0 0 0 0 0 0 lo\n"
        spirit._network(dev, route, route6)
        for args in ((dev + b" eth0: " + b"0 " * 16 + b"\n", route, route6),
                     (dev, route + b"eth0 0 0 0 0 0 0 0 0 0 0\n", route6),
                     (dev, route, route6.replace(b"lo", b"eth0"))):
            with self.assertRaises(Hold):
                spirit._network(*args)

    def test_actual_gated_child_descriptors_no_release(self):
        child = GatedOriginal(setup=lambda: None, run=lambda: None)
        try:
            # Only exercise the real benign pipe gate. No fake isolation
            # acceptance, release or kernel cgroup mutation.
            os.write(child.gate, b"P")
            _expect(child.ready, b"R", child.prefix_ns)
            self.assertTrue(select.select([child.ready], [], [], 0.25)[0])
            self.assertEqual(os.read(child.ready, 1), b"")
            child._close_pipe("ready")
            with ExitStack() as stack:
                proc = os.open("/proc/%d" % child.pid, spirit._DIR)
                stack.callback(os.close, proc)
                spirit._descriptors(proc, child.gate)
                other_r, other_w = os.pipe()
                stack.callback(os.close, other_r)
                stack.callback(os.close, other_w)
                with self.assertRaisesRegex(Hold, "SPIRIT_GATE_FD"):
                    spirit._descriptors(proc, other_w)
        finally:
            child.abort()
            self.assertNotEqual(child.reap(child.final_ns), 0)


    def test_exact_readonly_mounts_and_nested_refusal(self):
        raw = (b"21 1 8:1 / / ro - ext4 /dev/root rw\n"
               b"22 21 8:2 /original/runtime /forest/runtime ro - ext4 /dev/data rw\n"
               b"23 21 8:2 /original/models /forest/models ro - ext4 /dev/data rw\n")
        mounts = spirit._mount_records(raw)
        spirit._readonly_view(mounts, b"/", 21, no_children=False)
        spirit._readonly_view(mounts, b"/forest/runtime", 22, no_children=True)
        spirit._readonly_view(mounts, b"/forest/models", 23, no_children=True)
        with self.assertRaises(Hold):
            spirit._readonly_view(mounts, b"/forest/runtime", 23, no_children=True)
        for changed in (
                raw.replace(b"/forest/runtime ro", b"/forest/runtime rw"),
                raw + b"24 22 0:1 / /forest/runtime/lib rw - tmpfs tmpfs rw\n",
                raw + b"24 22 0:1 / /forest/runtime ro - tmpfs tmpfs ro\n"):
            with self.assertRaises(Hold):
                spirit._readonly_view(spirit._mount_records(changed),
                                      b"/forest/runtime", 22, no_children=True)
        with self.assertRaises(Hold):
            spirit._mount_records(raw + raw)
        self.assertEqual(spirit._mount_path(b"/hello\\040world"), b"/hello world")
        with self.assertRaises(Hold):
            spirit._mount_path(b"/hello\\000world")

    def test_actual_pinned_directory_identity_and_mount_id(self):
        # Actual kernel FD identity readback, no mount creation or claim
        # that the test runner is isolated or readonly.
        with ExitStack() as stack:
            root = os.open("/", spirit._DIR)
            stack.callback(os.close, root)
            original = os.open("/tmp", spirit._DIR)
            stack.callback(os.close, original)
            actual = spirit._open_input(root, spirit._input_path("/tmp"), stack)
            spirit._same_directory(actual, original)
            self.assertEqual(spirit._mount_id(actual), spirit._mount_id(original))
            with self.assertRaisesRegex(Hold, "SPIRIT_INPUT_REPLACED"):
                spirit._same_directory(actual, root)
            for path in ("/", "/tmp/../etc", "/tmp//x", "tmp", "/tmp/./x"):
                with self.assertRaises(Hold):
                    spirit._input_path(path)


if __name__ == "__main__":
    unittest.main()
