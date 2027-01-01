#!/usr/bin/env python3
"""Guarded cursor activation tests with isolated filesystem and fake IPC."""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("cursor", Path(__file__).resolve().parents[2] / "services/input/SwayCursorControl.py")
cursor = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cursor)


class Activation(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.journal = Path(self.tmp.name) / "recovery.json"
        self.identity = ["/socket", 1, 2]
        self.original = {"name": "Adwaita", "size": 32}
        self.target = {"name": cursor.PREFIX + "test", "size": 48}
        self.current = self.original.copy()

    def run_action(self, action, args):
        return cursor.operate(action, args, self.identity, self.journal, self.journal.parent)

    def review(self):
        return json.dumps({"current": self.current, "session": self.identity})

    def change(self, identity, expected, target):
        self.assertEqual(expected, self.current)
        self.assertTrue(self.journal.exists(), "recovery must precede mutation")
        self.current = target.copy()

    def ended_fixture(self):
        parent = self.journal.parent
        uid = cursor.os.getuid()
        self.identity = [str(parent / f"sway-ipc.{uid}.200.sock"), 1, 2]
        old = [str(parent / f"sway-ipc.{uid}.100.sock"), 1, 1]
        saved = {"version": 1, "session": old, "original": self.original,
                 "target": self.target}
        cursor.save_journal(self.journal, saved)
        return saved

    def test_persistent_apply_forget_remember_and_same_session_reset(self):
        selection = self.journal.with_name("selection.json")
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change), patch.object(cursor, "preference_for_current", return_value={"version": 1, "size": 48, "animated": True}):
            self.run_action("apply", [self.review(), "48", "on"])
            self.assertTrue(selection.exists())
            self.assertFalse(self.run_action("forget", [self.review()])["persistent"])
            self.assertFalse(selection.exists())
            self.assertTrue(self.run_action("remember", [self.review()])["persistent"])
            self.assertEqual(cursor.load_preference(selection), {"version": 1, "size": 48, "animated": True})
            self.assertEqual(self.run_action("resume-persisted", [])["status"], "already-applied")
            self.current = self.original.copy()
            self.assertEqual(self.run_action("resume-persisted", [])["status"], "applied")
            self.assertEqual(self.current, self.target)
            self.current = {"name": "DifferentTheme", "size": 24}
            with self.assertRaisesRegex(ValueError, "EXTERNAL_CURSOR_CHANGE"):
                self.run_action("resume-persisted", [])
            self.current = self.target.copy()
            self.run_action("restore", [self.review()])
            self.assertFalse(selection.exists())
            self.assertEqual(self.current, self.original)

    def test_persistent_new_login_owns_new_baseline(self):
        self.ended_fixture()
        selection = self.journal.with_name("selection.json")
        cursor.save_preference(selection, {"version": 1, "size": 48, "animated": False})
        self.current = {"name": None, "size": 24}
        baseline = self.current.copy()
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target) as package, patch.object(cursor, "set_cursor", side_effect=self.change):
            self.assertEqual(self.run_action("resume-persisted", [])["status"], "applied")
            self.assertEqual(package.call_args.args[1:], (baseline, 48, False))
            self.assertEqual(cursor.load_journal(self.journal)["session"], self.identity)
            self.assertEqual(cursor.load_journal(self.journal)["original"], baseline)
            self.assertEqual(len(list(self.journal.parent.glob("recovery.retired-*"))), 1)
            self.assertFalse(self.run_action("forget", [self.review()])["persistent"])
            self.assertEqual(self.current, self.target)
            self.assertEqual(self.run_action("resume-persisted", [])["status"], "not-configured")
            self.run_action("restore", [self.review()])
            self.assertEqual(self.current, baseline)

    def test_new_boot_same_socket_identity_owns_fresh_baseline(self):
        saved = self.ended_fixture()
        saved["session"] = self.identity
        saved["boot_id"] = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
        cursor.replace_journal(self.journal, cursor.load_journal(self.journal), saved)
        Path(self.identity[0]).touch()
        cursor.save_preference(self.journal.with_name("selection.json"),
                               {"version": 1, "size": 48, "animated": True})
        self.current = {"name": "Breeze", "size": 64}
        baseline = self.current.copy()
        new_boot = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"
        with patch.object(cursor, "boot_identity", return_value=new_boot), patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change):
            self.assertTrue(self.run_action("inspect", [])["recovery_retirable"])
            self.assertEqual(self.run_action("resume-persisted", [])["status"], "applied")
            record = cursor.load_journal(self.journal)
            self.assertEqual(record["boot_id"], new_boot)
            self.assertEqual(record["original"], baseline)
            self.run_action("restore", [self.review()])
            self.assertEqual(self.current, baseline)

    def test_stale_listener_needs_exact_owner_and_refused_connection(self):
        saved = self.ended_fixture()
        old = Path(saved["session"][0])
        active = {"pid": 200, "birth": 20, "pidns": 5}
        retired = {"pid": 100, "birth": 10, "pidns": 5}
        saved.update(boot_id=cursor.boot_identity(), socket_owner=retired)
        old.touch()
        # Existing regular files, an unknown previous owner, or a still-live
        # original process are never interpreted as ended socket evidence.
        with patch.object(cursor, "socket_owner", return_value=active), patch.object(cursor, "exact_socket", return_value=False), patch.object(cursor, "owner_ended", return_value=True):
            self.assertFalse(cursor.ended_session_recovery(saved, self.current, self.identity))
        with patch.object(cursor, "socket_owner", return_value=active), patch.object(cursor, "exact_socket", return_value=True), patch.object(cursor, "owner_ended", return_value=False):
            self.assertFalse(cursor.ended_session_recovery(saved, self.current, self.identity))
        with patch.object(cursor, "socket_owner", return_value=active), patch.object(cursor, "exact_socket", return_value=True), patch.object(cursor, "owner_ended", return_value=True), patch.object(cursor.socket, "socket") as probe:
            connection = probe.return_value.__enter__.return_value
            for error, expected in ((cursor.errno.ECONNREFUSED, True), (cursor.errno.EACCES, False), (cursor.errno.ETIMEDOUT, False)):
                connection.connect.side_effect = OSError(error, "synthetic")
                self.assertEqual(cursor.ended_session_recovery(saved, self.current, self.identity), expected)
            connection.connect.side_effect = None
            self.assertFalse(cursor.ended_session_recovery(saved, self.current, self.identity))
        self.assertTrue(old.exists(), "retirement never removes the socket node")
        self.assertFalse(cursor.retired_listener(dict(saved, socket_owner=None), self.identity))

    def test_peer_probe_failure_does_not_discard_or_transplant_witness(self):
        owner = {"pid": 100, "birth": 10, "pidns": 5}
        old = {"version": 1, "session": self.identity, "boot_id": cursor.boot_identity(),
               "original": self.original, "target": self.target, "socket_owner": owner}
        with patch.object(cursor, "socket_owner", return_value=None):
            self.assertEqual(cursor.committed_record(self.identity, self.original, self.target, old)["socket_owner"], owner)
            self.assertNotIn("socket_owner", cursor.committed_record(["/different",1,3], self.original, self.target, old))

    def test_process_birth_distinguishes_reused_pid_and_errors(self):
        witness = {"pid": 100, "birth": 10, "pidns": 5}
        for result, ended in ((10, False), (11, True)):
            with patch.object(cursor, "process_birth", return_value=result):
                self.assertEqual(cursor.owner_ended(witness), ended)
        with patch.object(cursor, "process_birth", side_effect=FileNotFoundError()):
            self.assertTrue(cursor.owner_ended(witness))
        with patch.object(cursor, "process_birth", side_effect=PermissionError()):
            self.assertFalse(cursor.owner_ended(witness))

    def test_no_preference_startup_has_no_ipc_or_files(self):
        state = self.journal.parent / "nonexistent"
        with patch.object(cursor, "locations", return_value=(state, state / "icons")), patch.object(cursor, "session") as session, patch.object(cursor.sys, "argv", ["helper", "resume-persisted"]), patch("builtins.print") as output:
            self.assertEqual(cursor.main(), 0)
            session.assert_not_called()
            self.assertFalse(state.exists())
            self.assertEqual(json.loads(output.call_args.args[0]),
                             {"status": "not-configured", "persistent": False})

    def test_preference_write_failure_reports_live_actual(self):
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change), patch.object(cursor, "save_preference", side_effect=OSError("disk full")):
            reply = self.run_action("apply", [self.review(), "48", "on"])
            self.assertTrue(reply["preference_write_failed"])
            self.assertFalse(reply["persistent"])
            self.assertEqual(reply["current"], self.target)
            self.assertTrue(reply["can_restore"])

    def test_resume_refuses_different_verified_live_selection(self):
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change) as change, patch.object(cursor, "preference_for_current", return_value={"version":1,"size":48,"animated":True}):
            self.run_action("apply", [self.review(), "48", "on"])
            cursor.save_preference(self.journal.with_name("selection.json"),
                                   {"version": 1, "size": 64, "animated": False})
            with self.assertRaisesRegex(ValueError, "SAVED_SELECTION_DIFFERS_FROM_LIVE"):
                self.run_action("resume-persisted", [])
            self.assertEqual(change.call_count, 1)

    def test_remember_requires_exact_committed_variant(self):
        saved = {"version": 1, "session": self.identity, "original": self.original, "target": self.target}
        with patch.object(cursor, "bundle_installer") as installer:
            installer.return_value.package_name.side_effect=lambda fallback,size,animated: self.target["name"] if animated else "other"
            self.assertEqual(cursor.preference_for_current(saved,self.target,self.identity),
                {"version": 1, "size": 48, "animated": True})
            with self.assertRaisesRegex(ValueError, "VERIFIED_SOUL_SELECTION_REQUIRED"):
                cursor.preference_for_current(saved,self.original,self.identity)

    def test_ended_session_inspect_is_read_only_and_apply_archives(self):
        saved = self.ended_fixture()
        self.current = {"name": None, "size": 24}
        baseline = self.current.copy()
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change):
            reply = self.run_action("inspect", [])
            self.assertTrue(reply["can_apply"])
            self.assertTrue(reply["recovery_retirable"])
            self.assertEqual(cursor.load_journal(self.journal), saved)
            self.assertFalse(list(self.journal.parent.glob("recovery.retired-*")))
            self.run_action("apply", [self.review(), "48", "on"])
            archives = list(self.journal.parent.glob("recovery.retired-*"))
            self.assertEqual(len(archives), 1)
            self.assertEqual(cursor.load_journal(archives[0]), saved)
            record = cursor.load_journal(self.journal)
            self.assertEqual(record["session"], self.identity)
            self.assertEqual(record["original"], baseline)
            self.run_action("restore", [self.review()])
            self.assertEqual(self.current, baseline)
            self.assertTrue(archives[0].exists())

    def test_old_socket_present_or_new_managed_cursor_refuses(self):
        saved = self.ended_fixture()
        old = Path(saved["session"][0])
        old.touch()
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package") as package:
            self.assertFalse(self.run_action("inspect", [])["can_apply"])
            with self.assertRaisesRegex(ValueError, "RECOVERY_SESSION_MISMATCH"):
                self.run_action("apply", [self.review(), "48", "on"])
            old.unlink()
            self.current = self.target
            self.assertFalse(self.run_action("inspect", [])["can_apply"])
            with self.assertRaisesRegex(ValueError, "RECOVERY_SESSION_MISMATCH"):
                self.run_action("apply", [self.review(), "48", "on"])
            package.assert_not_called()
            self.assertEqual(cursor.load_journal(self.journal), saved)

    def test_failed_package_does_not_retire_original_record(self):
        saved = self.ended_fixture()
        with patch.object(cursor, "observe", return_value=self.current), patch.object(cursor, "package", side_effect=ValueError("BUNDLE FAILED")):
            with self.assertRaisesRegex(ValueError, "BUNDLE FAILED"):
                self.run_action("apply", [self.review(), "48", "on"])
            self.assertEqual(cursor.load_journal(self.journal), saved)
            self.assertFalse(list(self.journal.parent.glob("recovery.retired-*")))

    def test_apply_and_restore(self):
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change):
            self.assertEqual(self.run_action("apply", [self.review(), "48", "on"])["status"], "applied")
            self.assertEqual(self.current, self.target)
            self.assertEqual(self.run_action("restore", [self.review()])["status"], "restored")
            self.assertEqual(self.current, self.original)
            self.assertFalse(self.journal.exists())

    def test_stale_review_never_builds_or_mutates(self):
        with patch.object(cursor, "observe", return_value=self.original), patch.object(cursor, "package") as package, patch.object(cursor, "set_cursor") as change:
            with self.assertRaisesRegex(ValueError, "STALE_REVIEW"):
                self.run_action("apply", ["{}", "48", "on"])
            package.assert_not_called()
            change.assert_not_called()

    def test_failed_apply_keeps_recovery_and_external_change_blocks_restore(self):
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=ValueError("FAILED")) as change:
            with self.assertRaisesRegex(ValueError, "FAILED"):
                self.run_action("apply", [self.review(), "48", "on"])
            self.assertTrue(self.journal.exists())
            self.assertFalse(self.journal.with_name("selection.json").exists())
            self.current = {"name": "Breeze", "size": 24}
            with self.assertRaisesRegex(ValueError, "EXTERNAL_CURSOR_CHANGE"):
                self.run_action("restore", [self.review()])
            self.assertEqual(change.call_count, 1)
            self.assertTrue(self.journal.exists())

    def test_observation_requires_supported_single_named_seat(self):
        for value in ([], [{"name": "seat0"}], [{"name": "seat0", "cursor_theme": {"name": None, "size": 24}}]):
            with patch.object(cursor, "ipc", return_value=value):
                with self.assertRaises(ValueError):
                    cursor.observe(self.identity)

    def test_default_requires_explicit_capability(self):
        state = {"name": None, "size": 24}
        seat = {"name": "seat0", "cursor_theme": state}
        for capability in (False, "true", True):
            with patch.object(cursor, "ipc", return_value=[dict(seat, cursor_default_reset_supported=capability)]):
                if capability is True:
                    self.assertEqual(cursor.observe(self.identity), state)
                else:
                    with self.assertRaisesRegex(ValueError, "DEFAULT_CURSOR_RESET_REQUIRES_SWAYPX_UPDATE"):
                        cursor.observe(self.identity)

    def test_default_journal_roundtrip(self):
        self.original = self.current = {"name": None, "size": 24}
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change):
            self.run_action("apply", [self.review(), "48", "on"])
            self.assertEqual(cursor.load_journal(self.journal)["original"], self.original)
            self.run_action("restore", [self.review()])
            self.assertEqual(self.current, self.original)
            self.assertFalse(self.journal.exists())

    def test_default_reset_command_and_capability_refusal(self):
        default = {"name": None, "size": 24}
        with patch.object(cursor, "observe", side_effect=[self.target, default]), patch.object(cursor, "seat_state", return_value=(self.target, True)), patch.object(cursor, "ipc", return_value=[{"success": True}]) as ipc:
            cursor.set_cursor(self.identity, self.target, default)
            ipc.assert_called_once_with(self.identity, ["seat", "seat0", "xcursor_theme_reset", "24"])
        with patch.object(cursor, "observe", return_value=self.target), patch.object(cursor, "seat_state", return_value=(self.target, False)), patch.object(cursor, "ipc") as ipc:
            with self.assertRaisesRegex(ValueError, "DEFAULT_CURSOR_RESET_REQUIRES_SWAYPX_UPDATE"):
                cursor.set_cursor(self.identity, self.target, default)
            ipc.assert_not_called()

    def test_reconfigure_preserves_original(self):
        second = {"name": cursor.PREFIX + "second", "size": 64}
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", side_effect=[self.target, second]) as package, patch.object(cursor, "set_cursor", side_effect=self.change):
            self.run_action("apply", [self.review(), "48", "on"])
            reply = self.run_action("apply", [self.review(), "64", "off"])
            self.assertTrue(reply["can_apply"])
            self.assertEqual(self.current, second)
            self.assertEqual(package.call_args.args[1], self.original)
            self.assertEqual(cursor.load_journal(self.journal)["original"], self.original)
            self.run_action("restore", [self.review()])
            self.assertEqual(self.current, self.original)

    def test_interrupted_reconfiguration_restores_either_live_state(self):
        second = {"name": cursor.PREFIX + "second", "size": 64}
        for switched in (False, True):
            with self.subTest(switched=switched):
                self.current = self.original.copy()
                with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", side_effect=[self.target, second]), patch.object(cursor, "set_cursor", side_effect=self.change):
                    self.run_action("apply", [self.review(), "48", "on"])
                    def interrupted(identity, expected, target):
                        if switched:
                            self.current = target.copy()
                        raise ValueError("INTERRUPTED")
                    with patch.object(cursor, "set_cursor", side_effect=interrupted):
                        with self.assertRaisesRegex(ValueError, "INTERRUPTED"):
                            self.run_action("apply", [self.review(), "64", "off"])
                    saved = cursor.load_journal(self.journal)
                    self.assertEqual(saved["version"], 2)
                    self.assertEqual(saved["original"], self.original)
                    self.assertTrue(self.run_action("inspect", [])["can_restore"])
                    self.run_action("restore", [self.review()])
                    self.assertEqual(self.current, self.original)
                    self.assertFalse(self.journal.exists())

    def test_repeated_real_packages_are_reused(self):
        icons = self.journal.parent / "icons"
        with patch.dict(cursor.os.environ, {"XCURSOR_PATH": str(icons)}):
            names = {}
            for size in cursor.SIZES:
                for animated in (False, True):
                    value = cursor.package(icons, self.original, size, animated)
                    names[size, animated] = value
            self.assertEqual(len(set(v["name"] for v in names.values())), 10)
            self.assertEqual(len(list(icons.iterdir())), 10)
            stamps = {p.name: (p.stat().st_ino, (p / "cursors/left_ptr").stat().st_mtime_ns)
                      for p in icons.iterdir()}
            for _ in range(2):
                for (size, animated), value in names.items():
                    self.assertEqual(cursor.package(icons, self.original, size, animated), value)
            self.assertEqual(stamps, {p.name: (p.stat().st_ino, (p / "cursors/left_ptr").stat().st_mtime_ns)
                                      for p in icons.iterdir()})
            # At the allocation cap, a known variant is still reusable.
            for i in range(6):
                (icons / (cursor.PREFIX + "legacy-" + str(i))).mkdir()
            self.assertEqual(cursor.package(icons, self.original, 48, True), names[48, True])
            with self.assertRaisesRegex(ValueError, "CURSOR_PACKAGE_LIMIT"):
                cursor.package(icons, {"name": "Breeze", "size": 24}, 48, True)

    def test_same_variant_does_not_write_ipc_again(self):
        with patch.object(cursor, "observe", side_effect=lambda _: self.current), patch.object(cursor, "package", return_value=self.target), patch.object(cursor, "set_cursor", side_effect=self.change) as change:
            self.run_action("apply", [self.review(), "48", "on"])
            before = self.journal.read_bytes()
            self.run_action("apply", [self.review(), "48", "on"])
            self.assertEqual(change.call_count, 1)
            self.assertEqual(self.journal.read_bytes(), before)

    def test_actual_command_requires_matching_readback(self):
        with patch.object(cursor, "observe", side_effect=[self.original, self.target]), patch.object(cursor, "ipc", return_value=[{"success": True}]) as ipc:
            cursor.set_cursor(self.identity, self.original, self.target)
            ipc.assert_called_once_with(self.identity, ["seat", "seat0", "xcursor_theme", self.target["name"], "48"])
        with patch.object(cursor, "observe", return_value=self.original), patch.object(cursor, "ipc", return_value=[{"success": True}]):
            with self.assertRaisesRegex(ValueError, "CURSOR_CHANGE_NOT_VERIFIED"):
                cursor.set_cursor(self.identity, self.original, self.target)


if __name__ == "__main__":
    unittest.main()
