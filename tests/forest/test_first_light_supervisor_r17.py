"""Benign original socket exchange; no provider, POST, cgroup or policy grant."""
import os
import socket
import time
import unittest
from unittest.mock import patch

import h14d_runtime_gate_r13 as gate
import first_light_supervisor_r17 as s


class SupervisorWireTests(unittest.TestCase):
    def make(self, mutate=None, *, local=False):
        def payload(fd):
            with socket.socket(fileno=fd) as sock:
                sock.settimeout(1)
                if sock.getsockname() != "" or not gate._kernel_abstract(sock.getpeername()):
                    raise AssertionError("unexpected autobind identity")
                arm = sock.recv(s._HOSTED_FRAME.size)
                marker, token, digest, deadline, op, attempt = s._HOSTED_FRAME.unpack(arm)
                expected_arm = s._LOCAL_ARM if local else s._HOSTED_ARM
                if (marker, op, attempt) != (expected_arm, s._ZERO, s._ZERO):
                    raise AssertionError("bad ARM")
                frame = s._HOSTED_FRAME.pack(s._LOCAL_POST if local else s._HOSTED_POST, token, digest,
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
            factory = s.LocalOriginalAdmissionExchange if local else s.OriginalAdmissionExchange
            wire = factory(child, token="c"*32,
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

    def test_local_original_request_receipt_no_hosted_grant(self):
        child, wire = self.make(local=True)
        profile = s.CHERRY_DESKTOP_PROFILE
        expected = s.prepare_chat_request(model=profile.model,
            messages=[{"role":"user","content":s.PROMPT}], endpoint=s.ENDPOINT,
            num_ctx=profile.num_ctx,max_predict=profile.max_predict)
        self.assertEqual(wire.digest.hex(),expected.body_sha256)
        self.assertTrue(self.ready(child,wire))
        self.assertEqual(s._HOSTED_FRAME.unpack(wire.held_grant_frame())[0],s._LOCAL_GRANT)
        with self.assertRaisesRegex(ValueError,"R18_MONITOR_ADMISSION"):
            s.HostedAdmissionMonitor(wire,None,runtime_fd=10)

    def test_local_exchange_refuses_hosted_post_marker(self):
        child, wire = self.make(lambda frame: s._HOSTED_POST+frame[4:],local=True)
        with self.assertRaisesRegex(ValueError,"R17_POST_BINDING"):
            self.ready(child,wire)
        with self.assertRaisesRegex(ValueError,"R17_POST_UNAVAILABLE"):
            wire.held_grant_frame()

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

    @staticmethod
    def _tcp_fixture(*rows):
        return (b"sl local_address rem_address st tx_queue rx_queue tr tm->when "
                b"retrnsmt uid timeout inode\n" + b"".join(
                    b"%d: %s %s %s 00000000:00000000 00:00000000 00000000 "
                    b"31001 0 %d\n" % (i, local, remote, state, inode)
                    for i, (local, remote, state, inode) in enumerate(rows)))

    def test_exact_listener_and_original_connected_client(self):
        server, client = b"0100007F:2CAA", b"0100007F:C001"
        rows = ((server, b"00000000:0000", b"0A", 11),
                (client, server, b"01", 12), (server, client, b"01", 13))
        raw = self._tcp_fixture(*rows)
        empty = self._tcp_fixture()
        self.assertEqual(s._listener_and_client(raw, empty,
            provider_fds={11, 13}, client_fds={12}), (11, 12))
        # A not-yet-accepted connection can be queued with inode zero.
        self.assertEqual(s._listener_and_client(self._tcp_fixture(
            *rows[:2], (server, client, b"01", 0)), empty,
            provider_fds={11}, client_fds={12}), (11, 12))

    def test_foreign_listener_or_connection_refused(self):
        server, client = b"0100007F:2CAA", b"0100007F:C001"
        rows = ((server, b"00000000:0000", b"0A", 11),
                (client, server, b"01", 12), (server, client, b"01", 13))
        raw = self._tcp_fixture(*rows)
        empty = self._tcp_fixture()
        for bad, pfds, cfds in (
            (raw, {13}, {12}), (raw, {11}, {12}), (raw, {11,13}, {99}),
            (self._tcp_fixture(*rows, (b"00000000:2CAA", b"00000000:0000", b"0A", 14)),
                {11,13,14}, {12}),
            (self._tcp_fixture(rows[0], (client, b"0100007F:2CAB", b"01", 12), rows[2]),
                {11,13}, {12}),
        ):
            with self.subTest(bad=bad, provider=pfds, client=cfds):
                with self.assertRaises(ValueError):
                    s._listener_and_client(bad, empty, provider_fds=pfds, client_fds=cfds)
        ipv6 = self._tcp_fixture((b"0"*32 + b":2CAA", b"0"*32 + b":0000", b"0A", 14))
        with self.assertRaisesRegex(ValueError, "R17_LISTENER_INVENTORY"):
            s._listener_and_client(raw, ipv6, provider_fds={11,13}, client_fds={12})

    def test_socket_inode_observation_is_actual_kernel_readback(self):
        a, b = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
        with a, b:
            proc = os.open("/proc/self", os.O_RDONLY | os.O_DIRECTORY)
            try:
                self.assertTrue({os.fstat(a.fileno()).st_ino,
                                 os.fstat(b.fileno()).st_ino} <= s._socket_inodes(proc))
            finally:
                os.close(proc)

    def test_monitor_services_only_after_valid_sample_and_never_grants(self):
        from types import SimpleNamespace
        child, wire = self.make()
        child.inner = SimpleNamespace(_check=lambda: None)
        trial = SimpleNamespace(inner=child.inner,
                                outer=SimpleNamespace(_check=lambda: None))
        fd = os.open(".", os.O_RDONLY | os.O_DIRECTORY)
        try:
            joined = s.HostedAdmissionMonitor(wire, trial, runtime_fd=fd)
            now = time.monotonic_ns()
            sample = SimpleNamespace(start_ns=now, end_ns=now, populated=1,
                                    levels=[SimpleNamespace(tasks=2)])
            from contextlib import contextmanager
            visited = []
            @contextmanager
            def witness(exchange, *, runtime_fd):
                self.assertIs(exchange, wire)
                self.assertEqual(runtime_fd, fd)
                visited.append(True)
                yield None
            import select
            self.assertTrue(select.select([child.admission_control], [], [], 1)[0])
            with patch.object(s.os, "geteuid", return_value=0), patch.object(
                    child, "_require_watchdog"), patch.object(
                    s, "retain_post_provider", witness):
                with self.assertRaisesRegex(ValueError, "R18_FINAL_AUTHORITY_HOLD"):
                    joined.observe_after_sample(sample)
            self.assertEqual(visited, [True])
            with self.assertRaisesRegex(ValueError, "R18_POST_NOT_GRANTED"):
                joined.require_granted()
        finally:
            os.close(fd)

    def test_monitor_refuses_invalid_sample_before_receiving_post(self):
        from types import SimpleNamespace
        child, wire = self.make()
        child.inner = SimpleNamespace(_check=lambda: None)
        trial = SimpleNamespace(inner=child.inner,
                                outer=SimpleNamespace(_check=lambda: None))
        fd = os.open(".", os.O_RDONLY | os.O_DIRECTORY)
        try:
            joined = s.HostedAdmissionMonitor(wire, trial, runtime_fd=fd)
            now = time.monotonic_ns()
            sample = SimpleNamespace(start_ns=now, end_ns=now, populated=0,
                                    levels=[SimpleNamespace(tasks=0)])
            with patch.object(s.os, "geteuid", return_value=0), patch.object(
                    child, "_require_watchdog"):
                with self.assertRaisesRegex(ValueError, "R18_MONITOR_SAMPLE"):
                    joined.observe_after_sample(sample)
            self.assertEqual(wire._state, "ARMED")
        finally:
            os.close(fd)
