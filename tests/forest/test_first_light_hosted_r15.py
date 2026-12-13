"""Fixed unit configuration tests: no unit, acquisition or cgroup writes."""
import os
import unittest
from unittest.mock import patch, Mock, call

import first_light_hosted_r15 as h


class HostedTests(unittest.TestCase):
    def test_fixed_original_unit_configuration(self):
        inputs = h.UnitInputs("a"*32, 31001, 31001, 10, 11, 12, 13, 14, os.getpid(), 15, 16)
        with patch.object(h.os, "fstat"):
            argv = h.unit_argv(inputs)
        self.assertEqual(argv[0], "/usr/bin/systemd-run")
        self.assertIn("--unit=forest-first-light-" + "a"*32 + ".service", argv)
        self.assertIn("--property=Delegate=cpu cpuset memory pids", argv)
        self.assertNotIn("--property=DelegateSubgroup=management", argv)
        self.assertIn("--property=PrivateNetwork=yes", argv)
        self.assertIn("--property=PrivateDevices=yes", argv)
        self.assertIn("--property=DevicePolicy=strict", argv)
        self.assertNotIn("--property=DevicePolicy=closed", argv)
        self.assertEqual(tuple(a for a in argv if a.startswith("--property=DeviceAllow=")),
                         tuple("--property=DeviceAllow=/dev/" + n + " rw"
                               for n in ("null", "zero", "full", "random", "urandom")))
        self.assertIn("--property=KillMode=control-group", argv)
        self.assertIn("--property=Restart=no", argv)
        self.assertIn("--property=RuntimeMaxSec=65s", argv)
        binds = next(a for a in argv if a.startswith("--property=BindReadOnlyPaths="))
        for fd, path in ((10,h.RUNTIME),(11,h.MODELS),(12,h.SOURCE),
                         (15,"/run/forest-first-light/payload-root")):
            self.assertIn("/proc/%d/fd/%d:%s" % (os.getpid(),fd,path), binds)
        scratch = next(a for a in argv if a.startswith("--property=TemporaryFileSystem="))
        self.assertIn("%s:rw,size=67108864,mode=0700,uid=31001,gid=31001" % h.SCRATCH, scratch)
        self.assertIn(",nodev,nosuid", scratch)
        self.assertEqual(argv[-16:], ("--", "/usr/bin/python3", "-I", "-B",
            str(h.SUPERVISOR), "a"*32, "31001", "31001", str(os.getpid()),
            "10", "11", "12", "13", "14", "15", "16"))

    def test_refuse_foreign_coordinator_and_malformed_inputs(self):
        good = ("a"*32, 31001, 31001, 10, 11, 12, 13, 14)
        with self.assertRaisesRegex(h.HostedHold, "R15_COORDINATOR"):
            h.unit_argv(h.UnitInputs(*good, os.getpid()+1, 15, 16))
        with self.assertRaisesRegex(h.HostedHold, "R15_ORIGINAL_ID"):
            h.unit_argv(h.UnitInputs("bad;unit", *good[1:], os.getpid(), 15, 16))
        with self.assertRaisesRegex(h.HostedHold, "R15_INPUT_FDS"):
            h.unit_argv(h.UnitInputs(*good[:4], 10, *good[5:], os.getpid(), 15, 16))
        with self.assertRaisesRegex(h.HostedHold, "R15_PAYLOAD_ID"):
            h.unit_argv(h.UnitInputs(good[0], 0, *good[2:], os.getpid(), 15, 16))

    def test_same_run_uses_original_deadline_and_existing_staging(self):
        from pathlib import Path
        root = Path("/unused-fixture")
        with patch.object(h.time, "monotonic", return_value=100), patch.object(
                h.stage, "run") as stage, patch.object(
                h.layout, "materialize", return_value=("runtime", "models")) as materialize:
            self.assertEqual(h.stage_same_run(root), ("runtime", "models"))
        stage.assert_called_once_with(root, diagnostic=True)
        materialize.assert_called_once_with(root, 100+h.stage.TOTAL_SECONDS)

    def test_original_directory_mount_id_is_actual(self):
        fd = h._dir(".")
        try:
            self.assertGreater(h._mount_id(fd), 0)
        finally:
            os.close(fd)

    @staticmethod
    def _status():
        return (b"Uid:\t31001 31001 31001 31001\n"
                b"Gid:\t31002 31002 31002 31002\nGroups:\n"
                b"NoNewPrivs:\t1\nSeccomp:\t2\nThreads:\t1\nTracerPid:\t0\n"
                + b"".join(name + b":\t0000000000000000\n" for name in
                           (b"CapInh", b"CapPrm", b"CapEff", b"CapBnd", b"CapAmb")))

    def test_child_transition_order_and_exact_final_status(self):
        effects = Mock()
        with patch.object(h.os, "getresuid", return_value=(0, 0, 0)), patch.object(
                h.os, "getpid", return_value=102), patch.object(h.os, "getppid",
                return_value=101), patch.object(h, "_cap_last", return_value=2), patch.object(
                h, "_prctl", effects.prctl), patch.object(h.os, "setgroups", effects.groups), patch.object(
                h.os, "setresgid", effects.gid), patch.object(h.os, "setresuid", effects.uid), patch.object(
                h, "_payload_status", return_value=self._status()):
            h.drop_payload_credentials(uid=31001, gid=31002, supervisor_pid=101)
        self.assertEqual(effects.mock_calls, [
            call.prctl(h.PR_SET_NO_NEW_PRIVS, 1),
            call.prctl(h.PR_CAP_AMBIENT, h.PR_CAP_AMBIENT_CLEAR_ALL),
            call.prctl(h.PR_SET_KEEPCAPS, 0),
            *[call.prctl(h.PR_CAPBSET_DROP, n) for n in range(3)],
            call.groups([]), call.gid(31002, 31002, 31002),
            call.uid(31001, 31001, 31001)])

    def test_transition_refuses_supervisor_and_failed_prctl(self):
        with patch.object(h.os, "getresuid", return_value=(0, 0, 0)), patch.object(
                h.os, "getpid", return_value=101), patch.object(h.os, "getppid",
                return_value=100), patch.object(h, "_prctl") as prctl:
            with self.assertRaisesRegex(h.HostedHold, "R15_CHILD_OWNER"):
                h.drop_payload_credentials(uid=31001, gid=31002, supervisor_pid=101)
            prctl.assert_not_called()
        with patch.object(h.os, "getresuid", return_value=(0, 0, 0)), patch.object(
                h.os, "getpid", return_value=102), patch.object(h.os, "getppid",
                return_value=101), patch.object(h, "_cap_last", return_value=2), patch.object(
                h, "_prctl", side_effect=h.HostedHold("fixture")) as prctl, patch.object(
                h.os, "setresuid") as change:
            with self.assertRaisesRegex(h.HostedHold, "fixture"):
                h.drop_payload_credentials(uid=31001, gid=31002, supervisor_pid=101)
            change.assert_not_called()

    def test_final_credentials_fail_closed(self):
        raw = self._status()
        h._check_payload_status(raw, 31001, 31002)
        for bad in (raw.replace(b"CapBnd:\t0000000000000000", b"CapBnd:\t0000000000000001"),
                    raw.replace(b"Seccomp:\t2", b"Seccomp:\t0"),
                    raw.replace(b"Groups:\n", b"Groups:\t31002\n"),
                    raw + b"Uid:\t31001 31001 31001 31001\n"):
            # Every mutation must actually alter the original witness.
            self.assertNotEqual(raw, bad)
            with self.assertRaisesRegex(h.HostedHold, "R15_PAYLOAD_STATUS"):
                h._check_payload_status(bad, 31001, 31002)
