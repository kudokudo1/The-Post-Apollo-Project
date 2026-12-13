"""Exact Git object proof and original coordinator order, no native staging."""
import os
from pathlib import Path
from types import SimpleNamespace
from contextlib import contextmanager
import unittest
from unittest.mock import patch, Mock

import first_light_coordinator_r21 as r


class CoordinatorTests(unittest.TestCase):
    def fixture(self):
        objects = {}
        def put(kind, raw):
            oid = r._git_digest(kind, raw)
            objects[(kind, oid)] = raw
            return oid
        def tree(items):
            return put("tree", b"".join(mode + b" " + name + b"\0" +
                bytes.fromhex(oid) for mode, name, oid in items))
        blob = put("blob", b"print('public fixture')\n")
        scripts = tree([(b"100644", b"first_light_trial_host.py", blob)])
        tests = tree([(b"100644", b"first_light_hosted_r15.py", blob),
                      (b"100644", b"first_light_supervisor_r20.py", blob)])
        root = tree([(b"40000", b"scripts", tree([(b"40000", b"forest", scripts)])),
                     (b"40000", b"tests", tree([(b"40000", b"forest", tests)]))])
        sha = put("commit", b"tree " + root.encode() + b"\n\nreview fixture\n")
        return objects, sha, blob

    def test_exact_commit_tree_and_blob_verification(self):
        objects, sha, blob = self.fixture()
        files = r._source_entries(lambda kind, oid: objects[(kind, oid)], sha)
        self.assertEqual(len(files), 3)
        self.assertIn("scripts/forest/first_light_trial_host.py", files)
        objects[("blob", blob)] += b"tamper"
        with self.assertRaisesRegex(ValueError, "R21_SOURCE_OBJECT"):
            r._source_entries(lambda kind, oid: objects[(kind, oid)], sha)

    def test_tree_refuses_duplicate_and_path_escape(self):
        oid = bytes(20)
        for raw in (b"100644 ../x\0"+oid,
                    (b"100644 x\0"+oid)*2, b"100644 x\0"+oid[:-1]):
            with self.assertRaises(ValueError):
                r._tree(raw)

    @staticmethod
    def env():
        return dict(zip(r.HOST_KEYS, ("github-hosted","X64","ubuntu24",
                    "2026.12.1","true","workflow_dispatch","1")))

    def test_exact_host_environment(self):
        self.assertEqual(r._host_env(self.env())["PATH"], "/usr/bin:/bin")
        for bad in (dict(self.env(), SECRET="fixture"),
                    dict(self.env(), GITHUB_RUN_ATTEMPT="2")):
            with self.assertRaisesRegex(ValueError, "R21_HOST_SCOPE"):
                r._host_env(bad)

    def test_coordinator_order_retains_original_handles_no_invocation(self):
        events = Mock()
        base = Mock()
        inputs = SimpleNamespace()
        @contextmanager
        def retain(token, **kw):
            events.retain(token, **kw)
            yield inputs
            events.close()
        with patch.object(r.os, "geteuid", return_value=0), patch.object(
                r, "_base", return_value=base), patch.object(
                r, "export_source", events.export), patch.object(
                r, "stage_original", events.stage), patch.object(
                r, "retain_unit_inputs", retain), patch.object(
                r, "unit_argv", return_value=("fixed-unit",)):
            with r.prepare_coordinator(token="a"*32, reviewed_sha="b"*40,
                    checkout=Path("/fixture"), reader_uid=1001,
                    reader_gid=1001, metadata=self.env()) as (actual, argv):
                self.assertIs(actual, inputs)
                self.assertEqual(argv, ("fixed-unit",))
                self.assertEqual([c[0] for c in events.mock_calls],
                                 ["export", "stage", "retain"])
        self.assertEqual([c[0] for c in events.mock_calls],
                         ["export", "stage", "retain", "close"])
        base.mkdir.assert_called_once_with(mode=0o700)


    def test_bounded_collection_actual_benign_subprocess(self):
        import sys
        opts = dict(env={"PATH":"/usr/bin:/bin"}, cwd="/")
        self.assertEqual(r._bounded_stdout([sys.executable, "-I", "-c",
            "print('ok')"], cap=3, timeout=2, **opts), b"ok\n")
        with self.assertRaisesRegex(ValueError, "R22_OUTPUT_LIMIT"):
            r._bounded_stdout([sys.executable, "-I", "-c",
                "print('x'*10000)"], cap=16, timeout=2, **opts)

    @staticmethod
    def unit_state(unit, **updates):
        snapshot = dict(zip(r._UNIT_FIELDS, (unit, "not-found", "inactive",
                        "dead", "", "0", "", "")))
        snapshot.update(updates)
        return snapshot

    def test_fixed_unit_transport_reports_terminal_not_inference(self):
        inputs = r.UnitInputs("a"*32,31001,31001,10,11,12,13,14,os.getpid(),15,16)
        unit = "forest-first-light-"+"a"*32+".service"
        terminal = self.unit_state(unit, LoadState="loaded", ActiveState="failed",
            SubState="failed", InvocationID="b"*32)
        proc = Mock()
        proc.wait.return_value = 2
        with patch.object(r.os, "geteuid", return_value=0), patch.object(
                r, "_unit_snapshot", side_effect=[self.unit_state(unit), terminal]), patch.object(
                r, "_scope_absent", return_value=True), patch.object(
                r, "_uid_in_use", return_value=False), patch.object(
                r, "unit_argv", return_value=("fixed",)), patch.object(
                r.subprocess, "Popen", return_value=proc) as launch, patch.object(
                r, "_unit_diagnostics") as diag:
            receipt = r._invoke_original_unit(inputs)
        diag.assert_called_once_with(unit)
        launch.assert_called_once()
        self.assertEqual(launch.call_args.args[0], ("fixed",))
        self.assertEqual(receipt.exit_status, 2)
        self.assertTrue(receipt.empty_observed)
        self.assertFalse(receipt.inference_verified)

    def test_existing_or_unretired_unit_refused(self):
        inputs = r.UnitInputs("a"*32,31001,31001,10,11,12,13,14,os.getpid(),15,16)
        unit = "forest-first-light-"+"a"*32+".service"
        active = self.unit_state(unit, LoadState="loaded", ActiveState="active")
        with patch.object(r.os, "geteuid", return_value=0), patch.object(
                r, "_unit_snapshot", return_value=active), patch.object(
                r.subprocess, "Popen") as launch:
            with self.assertRaisesRegex(ValueError, "R22_UNIT_NOT_FRESH"):
                r._invoke_original_unit(inputs)
            launch.assert_not_called()
        proc = Mock()
        proc.wait.return_value = 0
        with patch.object(r.os, "geteuid", return_value=0), patch.object(
                r, "_unit_snapshot", side_effect=[self.unit_state(unit), active]), patch.object(
                r, "_scope_absent", return_value=True), patch.object(
                r, "_uid_in_use", return_value=False), patch.object(
                r, "unit_argv", return_value=("fixed",)), patch.object(
                r.subprocess, "Popen", return_value=proc):
            with self.assertRaisesRegex(ValueError, "R22_UNIT_RETIREMENT_UNKNOWN"):
                r._invoke_original_unit(inputs)

    def test_fresh_scope_refuses_even_empty_existing_group(self):
        import stat
        unit = "forest-first-light-"+"a"*32+".service"
        with patch.object(r.Path, "lstat", return_value=SimpleNamespace(st_mode=stat.S_IFDIR)):
            self.assertFalse(r._scope_absent(unit, fresh=True))

    def test_clean_service_exit_requires_sealed_original_result(self):
        inputs = r.UnitInputs("a"*32,31001,31001,10,11,12,13,14,os.getpid(),15,16)
        unit = "forest-first-light-"+"a"*32+".service"
        proc = Mock()
        proc.wait.return_value = 0
        with patch.object(r.os, "geteuid", return_value=0), patch.object(
                r, "_unit_snapshot", side_effect=[self.unit_state(unit)]*2), patch.object(
                r, "_scope_absent", return_value=True), patch.object(
                r, "_uid_in_use", return_value=False), patch.object(
                r, "unit_argv", return_value=("fixed",)), patch.object(
                r.subprocess, "Popen", return_value=proc), patch.object(
                r, "read_sealed_result", side_effect=ValueError("R23_RESULT_UNSEALED")):
            with self.assertRaisesRegex(ValueError, "R23_RESULT_UNSEALED"):
                r._invoke_original_unit(inputs)

    def test_diagnostic_journal_filters_exact_unit_without_affecting_result(self):
        import contextlib
        import io
        unit = "forest-first-light-"+"a"*32+".service"
        buf = io.StringIO()
        with patch.object(r, "_bounded_stdout", return_value=(
                b"FIRST_LIGHT_DIAG STAGE CHILD_SETUP_DONE\n"
                b"arbitrary private path\n")) as read, contextlib.redirect_stderr(buf):
            r._unit_diagnostics(unit)
        self.assertEqual(buf.getvalue(), "FIRST_LIGHT_DIAG STAGE CHILD_SETUP_DONE\n")
        self.assertIn("--unit="+unit, read.call_args.args[0])
        self.assertEqual(read.call_args.kwargs["cap"],8192)
        buf = io.StringIO()
        with patch.object(r, "_bounded_stdout", side_effect=ValueError("secret")), contextlib.redirect_stderr(buf):
            r._unit_diagnostics(unit)
        self.assertEqual(buf.getvalue(),"FIRST_LIGHT_DIAG FAIL UNIT_JOURNAL_UNAVAILABLE\n")
