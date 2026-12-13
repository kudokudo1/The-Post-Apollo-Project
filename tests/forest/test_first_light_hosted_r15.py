"""Fixed unit configuration tests: no unit, acquisition or cgroup writes."""
import os
import unittest
from unittest.mock import patch

import first_light_hosted_r15 as h


class HostedTests(unittest.TestCase):
    def test_fixed_original_unit_configuration(self):
        inputs = h.UnitInputs("a"*32, 31001, 31001, 10, 11, 12, 13, 14, os.getpid())
        with patch.object(h.os, "fstat"):
            argv = h.unit_argv(inputs)
        self.assertEqual(argv[0], "/usr/bin/systemd-run")
        self.assertIn("--unit=forest-first-light-" + "a"*32 + ".service", argv)
        self.assertIn("--property=Delegate=cpu cpuset memory pids", argv)
        self.assertNotIn("--property=DelegateSubgroup=management", argv)
        self.assertIn("--property=PrivateNetwork=yes", argv)
        self.assertIn("--property=PrivateDevices=yes", argv)
        self.assertIn("--property=KillMode=control-group", argv)
        self.assertIn("--property=Restart=no", argv)
        self.assertIn("--property=RuntimeMaxSec=65s", argv)
        binds = next(a for a in argv if a.startswith("--property=BindReadOnlyPaths="))
        for fd, path in ((10,h.RUNTIME),(11,h.MODELS),(12,h.SOURCE)):
            self.assertIn("/proc/%d/fd/%d:%s" % (os.getpid(),fd,path), binds)
        scratch = next(a for a in argv if a.startswith("--property=TemporaryFileSystem="))
        self.assertIn("%s:rw,size=67108864,mode=0700,uid=31001,gid=31001" % h.SCRATCH, scratch)
        self.assertEqual(argv[-5:], ("--", "/usr/bin/python3", "-I", "-B", str(h.SUPERVISOR)))

    def test_refuse_foreign_coordinator_and_malformed_inputs(self):
        good = ("a"*32, 31001, 31001, 10, 11, 12, 13, 14)
        with self.assertRaisesRegex(h.HostedHold, "R15_COORDINATOR"):
            h.unit_argv(h.UnitInputs(*good, os.getpid()+1))
        with self.assertRaisesRegex(h.HostedHold, "R15_ORIGINAL_ID"):
            h.unit_argv(h.UnitInputs("bad;unit", *good[1:], os.getpid()))
        with self.assertRaisesRegex(h.HostedHold, "R15_INPUT_FDS"):
            h.unit_argv(h.UnitInputs(*good[:4], 10, *good[5:], os.getpid()))
        with self.assertRaisesRegex(h.HostedHold, "R15_PAYLOAD_ID"):
            h.unit_argv(h.UnitInputs(good[0], 0, *good[2:], os.getpid()))

    def test_same_run_uses_original_deadline_and_existing_staging(self):
        from pathlib import Path
        root = Path("/unused-fixture")
        with patch.object(h.time, "monotonic", return_value=100), patch.object(
                h.stage, "run") as stage, patch.object(
                h.layout, "materialize", return_value=("runtime", "models")) as materialize:
            self.assertEqual(h.stage_same_run(root), ("runtime", "models"))
        stage.assert_called_once_with(root)
        materialize.assert_called_once_with(root, 100+h.stage.TOTAL_SECONDS)

    def test_original_directory_mount_id_is_actual(self):
        fd = h._dir(".")
        try:
            self.assertGreater(h._mount_id(fd), 0)
        finally:
            os.close(fd)
