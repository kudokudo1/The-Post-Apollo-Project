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
