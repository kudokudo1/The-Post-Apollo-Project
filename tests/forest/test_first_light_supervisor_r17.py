"""Benign original socket exchange; no provider, POST, cgroup or policy grant."""
import os
import socket
import time
import unittest
from unittest.mock import patch

import h14d_runtime_gate_r13 as gate
import first_light_supervisor_r17 as s


class SupervisorWireTests(unittest.TestCase):
    def make(self, mutate=None):
        def payload(fd):
            with socket.socket(fileno=fd) as sock:
                sock.settimeout(1)
                if sock.getsockname() != "" or not gate._kernel_abstract(sock.getpeername()):
                    raise AssertionError("unexpected autobind identity")
                arm = sock.recv(s._HOSTED_FRAME.size)
                marker, token, digest, deadline, op, attempt = s._HOSTED_FRAME.unpack(arm)
                if (marker, op, attempt) != (s._HOSTED_ARM, s._ZERO, s._ZERO):
                    raise AssertionError("bad ARM")
                frame = s._HOSTED_FRAME.pack(s._HOSTED_POST, token, digest,
                    deadline, b"a"*16, b"b"*16)
                if mutate is not None:
                    frame = mutate(frame)
                sock.send(frame)
                # No grant is transmitted by the candidate. Stay alive for
                # parent observation; the original cleanup kills this child.
                sock.recv(s._HOSTED_FRAME.size)
        child = gate.GatedOriginal(setup=lambda: None, run=payload,
                                   admission_socket=True)
        self.addCleanup(lambda: (child.abort(), child.reap(child.final_ns))
                        if child.status is None else None)
        os.write(child.gate, b"P")
        gate._expect(child.ready, b"R", child.prefix_ns)
        gate._expect(child.ready, b"", child.prefix_ns)
        child._close_pipe("ready")
        child.phase = "SETUP_COMPLETE"
        # Test actual kernel sender credentials against the current benign
        # child identity. Root/placement/watchdog are fixture-only here.
        with patch.object(s.os, "geteuid", return_value=0), patch.object(
                s, "_id", side_effect=lambda x: x), patch.object(
                child, "_require_watchdog"), patch.object(child, "_check_placement"):
            wire = s.OriginalAdmissionExchange(child, token="c"*32,
                                               uid=os.getuid(), gid=os.getgid())
            wire.queue_arm()
            child.release()
        return child, wire

    def ready(self, child, wire):
        import select
        self.assertTrue(select.select([child.admission_control], [], [], 1)[0])
        with patch.object(s.os, "geteuid", return_value=0), patch.object(
                child, "_require_watchdog"):
            return wire.receive_post_if_ready()

    def test_actual_original_post_receipt_no_grant(self):
        child, wire = self.make()
        self.assertTrue(self.ready(child, wire))
        self.assertEqual(s._HOSTED_FRAME.unpack(wire.held_grant_frame()),
            (s._HOSTED_GRANT, bytes.fromhex("c"*32), wire.digest,
             child.stop_ns, b"a"*16, b"b"*16))
        with self.assertRaisesRegex(ValueError, "R17_ORIGINAL_SPENT"):
            wire.receive_post_if_ready()

    def test_wrong_digest_spends_original(self):
        child, wire = self.make(lambda f: f[:20] + b"z"*32 + f[52:])
        with self.assertRaisesRegex(ValueError, "R17_POST_BINDING"):
            self.ready(child, wire)
        with self.assertRaisesRegex(ValueError, "R17_POST_UNAVAILABLE"):
            wire.held_grant_frame()
        with self.assertRaisesRegex(ValueError, "R17_ORIGINAL_SPENT"):
            wire.receive_post_if_ready()

    def test_truncated_original_packet_refuses(self):
        child, wire = self.make(lambda f: f[:-1])
        with self.assertRaisesRegex(ValueError, "HOSTED_ADMISSION_CHANNEL_REFUSED"):
            self.ready(child, wire)
        with self.assertRaisesRegex(ValueError, "R17_POST_UNAVAILABLE"):
            wire.held_grant_frame()

    def test_kernel_abstract_shape_is_not_a_filesystem_address(self):
        self.assertTrue(gate._kernel_abstract(b"\x001a2b3"))
        for name in ("", "/tmp/foreign", b"\x00foreign", b"\x001A2B3"):
            self.assertFalse(gate._kernel_abstract(name))
