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


    def test_effective_device_query_bounded_original_scope(self):
        # Exercise the real Linux UAPI packing and refusal logic without
        # acquiring capabilities, loading BPF or calling the host kernel.
        import ctypes
        import struct
        from unittest.mock import patch
        for count, values in ((2, (7, 9)), (0, ()), (17, ()),
                              (2, (7, 7)), (2, (7, 0))):
            def query(command, attr):
                self.assertEqual(command, spirit._BPF_QUERY)
                fd, attach, flags, _, ptr, cap = struct.unpack_from("<IIIIQI", attr)
                self.assertEqual((fd, attach, flags, cap), (19, 6, 1, 16))
                ids = (ctypes.c_uint32 * cap).from_address(ptr)
                for i, value in enumerate(values):
                    ids[i] = value
                struct.pack_into("<I", attr, 24, count)
                return 0
            with patch.object(spirit, "_bpf", side_effect=query):
                if values == (7, 9):
                    self.assertEqual(spirit._effective_device_ids(19), values)
                else:
                    with self.assertRaises(Hold):
                        spirit._effective_device_ids(19)

    def test_device_program_info_no_maps_and_exact_instructions(self):
        import ctypes
        import hashlib
        import struct
        from unittest.mock import patch
        # Valid minimal exit/return sequence as byte data only; not a
        # reviewed effective allowlist and not loaded or executed.
        data = bytes.fromhex("b7000000000000009500000000000000")
        def syscall(command, attr):
            if command == spirit._BPF_GET_FD_BY_ID:
                self.assertEqual(struct.unpack_from("<I", attr)[0], 7)
                return os.open("/dev/null", os.O_RDONLY)
            self.assertEqual(command, spirit._BPF_INFO_BY_FD)
            _, length, ptr = struct.unpack("<IIQ", attr)
            self.assertEqual(length, 64)
            info = (ctypes.c_ubyte * length).from_address(ptr)
            size, dest = struct.unpack_from("<I", info, 20)[0], struct.unpack_from("<Q", info, 32)[0]
            if dest:
                self.assertEqual(size, len(data))
                ctypes.memmove(dest, data, len(data))
            struct.pack_into("<II", info, 0, 15, 7)
            struct.pack_into("<I", info, 20, len(data))
            struct.pack_into("<Q", info, 40, 123)
            struct.pack_into("<I", info, 52, 0)
            return 0
        with patch.object(spirit, "_bpf", side_effect=syscall), ExitStack() as stack:
            _, info, observed = spirit._read_device_program(7, stack)
            self.assertEqual(info, ((15, 7), len(data), 123, 0))
            self.assertEqual(observed, data)
            self.assertEqual(spirit._reviewed_program_digest(observed),
                             hashlib.sha256(data).hexdigest())
        for bad in (((15, 7), 16, 123, 1), ((15, 7), 8193, 123, 0),
                    ((15, 9), 16, 123, 0), ((15, 7), 0, 123, 0)):
            with patch.object(spirit, "_bpf", side_effect=lambda *a: os.open("/dev/null", os.O_RDONLY)), \
                 patch.object(spirit, "_program_info", return_value=bad), ExitStack() as stack:
                with self.assertRaisesRegex(Hold, "SPIRIT_DEVICE_PROGRAM_UNSUPPORTED"):
                    spirit._read_device_program(7, stack)


    def test_device_profile_requires_exact_headless_rules(self):
        import struct
        # Independent fixture in the selected systemd v255 instruction
        # grammar; this is never loaded into the kernel.
        words = [
            (0x61, 0x12, 0, 0), (0x54, 2, 0, 65535),
            (0x61, 0x13, 0, 0), (0x74, 3, 0, 16),
            (0x61, 0x14, 4, 0), (0x61, 0x15, 8, 0),
        ]
        for minor, jump in zip((9, 3, 8, 5, 7), (30, 23, 16, 9, 2)):
            words.extend((
                (0xbc, 0x31, 0, 0), (0x54, 1, 0, 6),
                (0x5d, 0x31, 4, 0), (0x55, 2, 3, 2),
                (0x55, 4, 2, 1), (0x55, 5, 1, minor),
                (0x05, 0, jump, 0),
            ))
        words.extend(((0xb7, 0, 0, 0), (0x05, 0, 1, 0),
                      (0xb7, 0, 0, 1), (0x95, 0, 0, 0)))
        pack = lambda entries: b"".join(struct.pack("<BBhi", *v) for v in entries)
        valid = pack(words)
        spirit._verify_headless_device_program(valid)
        # Device type, GPU major, mknod, duplicate, broader jump,
        # changed default, arbitrary instruction and truncated program.
        for index, replacement in (
                (9, (0x55, 2, 3, 1)),
                (10, (0x55, 4, 2, 226)),
                (7, (0x54, 1, 0, 7)),
                (18, (0x55, 5, 1, 9)),
                (12, (0x05, 0, 31, 0)),
                (41, (0xb7, 0, 0, 1)),
                (0, (0x85, 0, 0, 1)),
        ):
            changed = words.copy()
            changed[index] = replacement
            with self.subTest(index=index), self.assertRaises(Hold):
                spirit._verify_headless_device_program(pack(changed))
        for bad in (valid[:-8], valid+b"\0", valid+b"\0"*8, b""):
            with self.assertRaises(Hold):
                spirit._verify_headless_device_program(bad)


    def test_scratch_is_private_bounded_empty_tmpfs(self):
        from types import SimpleNamespace
        from unittest.mock import patch
        raw = (b"21 1 8:1 / / ro - ext4 /dev/root rw\n"
               b"25 21 0:44 / /run/forest-first-light/scratch rw,nosuid,nodev - tmpfs tmpfs rw\n")
        records = spirit._mount_records(raw)
        mode = SimpleNamespace(st_mode=0o040700, st_uid=31001, st_gid=31002)
        usage = SimpleNamespace(f_frsize=4096, f_blocks=16384,
                                f_flag=os.ST_NOSUID | os.ST_NODEV)
        with patch.object(spirit, "_mount_id", return_value=25), \
             patch.object(spirit.os, "fstat", return_value=mode), \
             patch.object(spirit.os, "fstatvfs", return_value=usage), \
             patch.object(spirit.os, "listdir", return_value=[]):
            spirit._scratch_view(records, raw, 19, uid=31001, gid=31002)
            for bad in (raw.replace(b"- tmpfs tmpfs", b"- ext4 /dev/root"),
                        raw + b"26 25 0:45 / /run/forest-first-light/scratch/nested rw - tmpfs tmpfs rw\n"):
                with self.assertRaises(Hold):
                    spirit._scratch_view(spirit._mount_records(bad), bad, 19,
                                         uid=31001, gid=31002)
            with self.assertRaises(Hold):
                spirit._scratch_view(records, raw, 19, uid=31000, gid=31002)
            usage.f_blocks += 1
            with self.assertRaises(Hold):
                spirit._scratch_view(records, raw, 19, uid=31001, gid=31002)
            usage.f_blocks -= 1
            usage.f_flag = os.ST_NOSUID
            with self.assertRaises(Hold):
                spirit._scratch_view(records, raw, 19, uid=31001, gid=31002)
            usage.f_flag |= os.ST_NODEV
            with patch.object(spirit.os, "listdir", return_value=["unexpected"]):
                with self.assertRaises(Hold):
                    spirit._scratch_view(records, raw, 19, uid=31001, gid=31002)


    def test_actual_gated_original_socket_descriptor_identity(self):
        from unittest.mock import patch
        import socket
        child = GatedOriginal(setup=lambda: None, run=lambda fd: None,
                              admission_socket=True)
        try:
            os.write(child.gate, b"P")
            _expect(child.ready, b"R", child.prefix_ns)
            _expect(child.ready, b"", child.prefix_ns)
            child._close_pipe("ready")
            with ExitStack() as stack:
                proc = os.open("/proc/%d" % child.pid, spirit._DIR)
                stack.callback(os.close, proc)
                ids = spirit._descriptors(proc, child.gate, original=child)
                self.assertEqual(set(ids), {child.admission_child_identity[1],
                                            child.admission_parent_identity[1]})
                # This is a benign host-namespace pair, not proof that
                # the test runner itself has an exclusive network namespace.
                with open("/proc/net/unix", "rb") as source:
                    rows = source.read().splitlines()
                pair = b"\n".join([rows[0], *(r for r in rows[1:]
                    if len(r.split()) >= 7 and r.split()[6] in
                    {str(i).encode() for i in ids})])
                spirit._unix_inventory(pair, ids)
                with self.assertRaises(Hold):
                    spirit._descriptors(proc, child.gate)
                with patch.object(child, "admission_child_identity",
                                  child.admission_parent_identity):
                    with self.assertRaises(Hold):
                        spirit._descriptors(proc, child.gate, original=child)
                left, right = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
                with left, right, patch.object(child, "admission_control", left.fileno()):
                    with self.assertRaises(Hold):
                        spirit._descriptors(proc, child.gate, original=child)
        finally:
            child.abort()
            self.assertNotEqual(child.reap(child.final_ns), 0)

    def test_only_exact_unnamed_connected_admission_pair(self):
        raw = (b"Num RefCount Protocol Flags Type St Inode Path\n"
               b"00000000: 00000003 00000000 00000000 0005 03 41\n"
               b"00000000: 00000003 00000000 00000000 0005 03 42\n")
        spirit._unix_inventory(raw, (42, 41))
        for bad in (raw.replace(b" 42\n", b" 43\n"),
                    raw.replace(b" 42\n", b" 42 /host/socket\n"),
                    raw.replace(b"0005 03", b"0001 03"),
                    raw.replace(b"0005 03", b"0005 01"),
                    raw + raw.splitlines()[-1] + b"\n",
                    b"\n".join(raw.splitlines()[:2])):
            with self.assertRaises(Hold):
                spirit._unix_inventory(bad, (41, 42))


    def test_restricted_root_exact_mount_profile(self):
        raw = (b"21 1 8:1 /payload / ro,nosuid,nodev - ext4 /dev/root rw\n"
               b"22 21 0:21 / /proc ro,nosuid,nodev,noexec - proc proc rw,hidepid=invisible\n"
               b"23 21 8:1 /runtime /run/forest-first-light/runtime ro,nosuid,nodev - ext4 /dev/root rw\n"
               b"24 21 8:1 /models /run/forest-first-light/models ro,nosuid,nodev,noexec - ext4 /dev/root rw\n"
               b"25 21 8:1 /source /run/forest-first-light/source ro,nosuid,nodev,noexec - ext4 /dev/root rw\n"
               b"26 21 0:44 / /run/forest-first-light/scratch rw,nosuid,nodev,noexec - tmpfs tmpfs rw\n"
               + b"".join(("%d 21 0:55 /%s /dev/%s ro,nosuid,noexec - tmpfs tmpfs rw\n"
                            % (i, n, n)).encode() for i, n in enumerate(
                                ("null", "zero", "full", "random", "urandom"), 27)))
        self.assertEqual(len(spirit._restricted_mounts(raw)), 11)
        spirit._restricted_mounts(raw.replace(b"hidepid=invisible", b"hidepid=2"))
        for bad in (raw.replace(b"hidepid=invisible", b"hidepid=0"),
                    raw.replace(b"ro,nosuid,nodev - ext4", b"ro,nodev - ext4", 1),
                    raw.replace(b"noexec - proc", b"noexec shared:17 - proc"),
                    raw.replace(b"scratch rw,nosuid,nodev,noexec", b"scratch rw,nosuid,nodev"),
                    raw.replace(b"/dev/null ro,nosuid,noexec", b"/dev/null ro,nosuid,nodev,noexec"),
                    raw.replace(b"/dev/zero ", b"/dev/null "),
                    raw + b"33 21 0:66 / /sys/fs/cgroup rw - cgroup2 cgroup rw\n",
                    b"\n".join(raw.splitlines()[:-1])):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                spirit._restricted_mounts(bad)

    def test_selected_render_mount_profile_is_exact_and_opt_in(self):
        raw = (b"21 1 8:1 /payload / ro,nosuid,nodev - ext4 /dev/root rw\n"
               b"22 21 0:21 / /proc ro,nosuid,nodev,noexec - proc proc rw,hidepid=2\n"
               b"23 21 8:1 /runtime /run/forest-first-light/runtime ro,nosuid,nodev - ext4 /dev/root rw\n"
               b"24 21 8:1 /models /run/forest-first-light/models ro,nosuid,nodev,noexec - ext4 /dev/root rw\n"
               b"25 21 8:1 /source /run/forest-first-light/source ro,nosuid,nodev,noexec - ext4 /dev/root rw\n"
               b"26 21 0:44 / /run/forest-first-light/scratch rw,nosuid,nodev,noexec - tmpfs tmpfs rw\n"
               + b"".join(("%d 21 0:55 /%s /dev/%s ro,nosuid,noexec - tmpfs tmpfs rw\n"
                            % (i, n, n)).encode() for i, n in enumerate(
                                ("null", "zero", "full", "random", "urandom"), 27)))
        path = b"/dev/dri/renderD128"
        gpu = b"32 21 0:55 /dri/renderD128 /dev/dri/renderD128 ro,nosuid,noexec - devtmpfs udev rw\n"
        self.assertEqual(len(spirit._restricted_mounts(raw+gpu, render_path=path)), 12)
        with self.assertRaises(Hold):
            spirit._restricted_mounts(raw+gpu)
        for bad in (raw, raw+gpu.replace(b"renderD128", b"renderD129"),
                    raw+gpu.replace(b"ro,nosuid,noexec", b"ro,nosuid,nodev,noexec"),
                    raw+gpu.replace(b"ro,nosuid,noexec", b"rw,nosuid,noexec"),
                    raw+gpu.replace(b"noexec -", b"noexec shared:4 -"),
                    raw+gpu+b"33 21 0:55 /kfd /dev/kfd ro,nosuid,noexec - devtmpfs udev rw\n",
                    raw+gpu+b"33 21 0:55 /dri /dev/dri ro,nosuid,noexec - devtmpfs udev rw\n"):
            with self.subTest(bad=bad), self.assertRaises(Hold):
                spirit._restricted_mounts(bad, render_path=path)
        for wrong in (b"/dev/kfd", b"/dev/dri/renderD256", b"/dev/dri/card0"):
            with self.assertRaises(Hold):
                spirit._restricted_mounts(raw+gpu, render_path=wrong)


    def test_post_unix_only_original_kernel_autobind_pair(self):
        raw = (b"Num RefCount Protocol Flags Type St Inode Path\n"
               b"00000000: 00000003 00000000 00000000 0005 03 41 @123ab\n"
               b"00000000: 00000003 00000000 00000000 0005 03 42 @abcde\n")
        spirit._post_unix(raw, (41, 42))
        for bad in (raw.replace(b"@abcde", b"/tmp/foreign"),
                    raw.replace(b"@abcde", b"@abcdef"),
                    raw.replace(b" 42 ", b" 43 "),
                    raw + raw.splitlines()[-1] + b"\n"):
            with self.assertRaises(Hold):
                spirit._post_unix(bad, (41, 42))

    def test_post_tcp_only_original_loopback_and_retired_metadata(self):
        header = b"sl local_address rem_address st tx_queue tr tm->when retrnsmt uid timeout inode\n"
        def row(local, remote, state, inode):
            return ("0: %s %s %s 0 0 0 0 0 %d\n"
                    % (local, remote, state, inode)).encode()
        addr, client = "0100007F:2CAA", "0100007F:BEEF"
        tcp = (header + row(addr, "00000000:0000", "0A", 51)
               + row(client, addr, "01", 52) + row(addr, client, "01", 53)
               + row("0100007F:ABCD", addr, "06", 0))
        kwargs = dict(pair=(41, 42), client_sockets={41, 52}, provider_sockets={51, 53})
        spirit._post_tcp_inventory(tcp, header, **kwargs)
        for bad in (tcp.replace(b"0100007F:ABCD", b"01020304:ABCD"),
                    tcp.replace(b"06 0 0 0 0 0 0", b"06 0 0 0 0 0 99"),
                    tcp + row("0100007F:CAFE", addr, "01", 54)):
            with self.assertRaises(Hold):
                spirit._post_tcp_inventory(bad, header, **kwargs)
        with self.assertRaises(Hold):
            spirit._post_tcp_inventory(tcp, header,
                **dict(kwargs, client_sockets={41, 52, 99}))

    def test_actual_original_provider_pidfd_descriptor_and_foreign_refusal(self):
        # Real benign fork, real kernel pidfd and original admission socket.
        # The test parent is merely the fixture target, not an Ollama process.
        import socket
        target = os.getpid()
        def payload(fd):
            with socket.socket(fileno=fd) as channel:
                pidfd = os.pidfd_open(target)
                try:
                    channel.send(b"F")
                    channel.recv(1)
                finally:
                    os.close(pidfd)
        child = GatedOriginal(setup=lambda: None, run=payload,
                              admission_socket=True)
        try:
            os.write(child.gate, b"P")
            _expect(child.ready, b"R", child.prefix_ns)
            _expect(child.ready, b"", child.prefix_ns)
            child._close_pipe("ready")
            # Primitive-only benign test, never call real release or issue
            # native authority, mount anything, or mutate a cgroup.
            os.write(child.gate, b"G")
            child._close_pipe("gate")
            self.assertTrue(select.select([child.admission_control], [], [], 1)[0])
            self.assertEqual(os.read(child.admission_control, 1), b"F")
            with ExitStack() as stack:
                proc = os.open("/proc/%d" % child.pid, spirit._DIR)
                stack.callback(os.close, proc)
                self.assertEqual(spirit._post_descriptors(proc, original=child,
                    provider_pid=target), {child.admission_child_identity[1]})
                with self.assertRaisesRegex(Hold, "SPIRIT_POST_PROVIDER_PIDFD"):
                    spirit._post_descriptors(proc, original=child, provider_pid=child.pid)
                with self.assertRaises(Hold):
                    spirit._post_descriptors(proc, original=child, provider_pid=target,
                                             provider=True)
        finally:
            child.abort()
            child.reap(child.final_ns)


    def test_fedora_root_library_profile_not_hosted_or_broader(self):
        from pathlib import Path
        from types import SimpleNamespace
        from unittest.mock import patch
        import tempfile
        import first_light_root_r19 as builder
        # Actual private fixture files; fake only root ownership for
        # nonroot offline CI. No chroot or mounts.
        with tempfile.TemporaryDirectory() as tmp, ExitStack() as stack:
            base = Path(tmp)
            for name in ("usr/bin", "usr/lib", "usr/lib64/python3.14"):
                (base / name).mkdir(parents=True)
            for name in builder.FEDORA_LIBRARIES:
                path = base / "usr/lib64" / name
                path.write_bytes(b"fixture")
                path.chmod(0o555 if name == "ld-linux-x86-64.so.2" else 0o444)
            def directory(path):
                fd = os.open(base / path, spirit._DIR)
                stack.callback(os.close, fd)
                return fd
            actual_stat = os.stat
            def owner_stat(name, *args, **kwargs):
                st = actual_stat(name, *args, **kwargs)
                if name in builder.FEDORA_LIBRARIES and kwargs.get("dir_fd") is not None:
                    return SimpleNamespace(st_mode=st.st_mode, st_uid=0,
                                           st_nlink=st.st_nlink)
                return st
            with patch.object(spirit.os, "stat", side_effect=owner_stat):
                spirit._root_library_layout(directory, fedora=True)
                with self.assertRaises(Hold):
                    spirit._root_library_layout(directory, fedora=False)
                foreign = base / "usr/lib64/foreign.so"
                foreign.write_bytes(b"foreign")
                with self.assertRaises(Hold):
                    spirit._root_library_layout(directory, fedora=True)
                foreign.unlink()
                library = base / "usr/lib64/libc.so.6"
                library.chmod(0o644)
                with self.assertRaises(Hold):
                    spirit._root_library_layout(directory, fedora=True)
                library.chmod(0o444)
                loader = base / "usr/lib64/ld-linux-x86-64.so.2"
                loader.unlink()
                loader.symlink_to("libc.so.6")
                with self.assertRaises(Hold):
                    spirit._root_library_layout(directory, fedora=True)

    def test_local_root_and_post_wrappers_keep_platform_separate(self):
        from unittest.mock import patch
        original = object()
        kwargs = dict(root_fd=11, host_mount_fd=12, runtime_fd=13,
                      models_fd=14, source_fd=15, uid=31001, gid=31001)
        with patch.object(spirit, "_verify_root") as verify:
            spirit.verify_restricted_root(original, **kwargs)
            verify.assert_called_once_with(original, **kwargs, fedora=False)
            verify.reset_mock()
            spirit.verify_local_restricted_root(original, **kwargs)
            verify.assert_called_once_with(original, **kwargs, fedora=True)
        kwargs.update(host_net_fd=16, device_profile=((1, 2, "fixture"),))
        with patch.object(spirit, "_verify_post") as verify:
            spirit.verify_current_post_isolation(original, **kwargs)
            verify.assert_called_once_with(original, **kwargs, fedora=False)
            verify.reset_mock()
            spirit.verify_local_current_post_isolation(original, **kwargs)
            verify.assert_called_once_with(original, **kwargs, fedora=True)


    def test_local_recipient_actual_pty_currentness(self):
        # Benign original process in its own controlling terminal. Read
        # only actual proc and tty metadata; no privilege or provider.
        import pty
        import termios
        import fcntl
        import first_light_local_authority as local
        master, slave = pty.openpty()
        read_fd, write_fd = os.pipe()
        pid = os.fork()
        if pid == 0:
            try:
                os.close(master)
                os.close(read_fd)
                os.setsid()
                fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
                os.tcsetpgrp(slave, os.getpgrp())
                local._direct_recipient(slave)
                os.write(write_fd, b"R")
                os.read(slave, 1)
                os._exit(0)
            except BaseException:
                os._exit(2)
        os.close(write_fd)
        os.close(slave)
        try:
            self.assertTrue(select.select([read_fd], [], [], 3)[0])
            self.assertEqual(os.read(read_fd, 1), b"R")
            state = local._recipient(pid, slave)
            self.assertEqual(state["session"], pid)
            self.assertEqual(state["pgrp"], pid)
            with self.assertRaises((ValueError, OSError)):
                local._recipient(pid, master)
        finally:
            os.kill(pid, 9)
            os.waitpid(pid, 0)
            os.close(master)
            os.close(read_fd)

    def test_local_disposition_exact_binding_and_nonroot_refusal(self):
        from unittest.mock import patch
        import first_light_local_authority as local
        from first_light_provider_r14 import LocalProviderPin
        pin = LocalProviderPin("b"*64, 4096)
        value = local._binding("a"*32, "c"*40, pin, 31001, 31001, 123)
        self.assertEqual(value["model"], "Cherry:Tree")
        self.assertEqual(value["disposition"], local.DISPOSITION)
        self.assertEqual(value["resource_profile"], "LOCAL_CHERRY_CPU_QUALIFICATION")
        self.assertEqual(local._decode(local._encode(value)), value)
        for raw in (b'{"a":1,"a":1}', b'{"b":2, "a":1}', b'[]'):
            with self.assertRaises(ValueError):
                local._decode(raw)
        with self.assertRaises(ValueError):
            local._binding("a"*32, "main", pin, 31001, 31001, 123)
        with patch.object(local.os, "getresuid", return_value=(1000,1000,1000)):
            with self.assertRaisesRegex(ValueError, "SPIRIT_LOCAL_COORDINATOR"):
                local.new_local_disposition("a"*32, reviewed_sha="c"*40,
                    local_pin=pin, uid=31001, gid=31001, recipient_fd=10,
                    coordinator_pidfd=11)


if __name__ == "__main__":
    unittest.main()
