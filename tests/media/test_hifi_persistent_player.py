#!/usr/bin/env python3
"""Mock the service manager; tests never launch a player or touch real sockets."""
import sys
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
import hifi_persistent_player as manager


class PlayerManagerTests(unittest.TestCase):
    def test_start_radio_only_with_verified_output_without_library_arguments(self):
        with patch.object(manager, "runtime", return_value=Path("/tmp/test")), \
             patch.object(manager, "inspect", side_effect=[{"state":"idle"},{"state":"ready","peer":"3:123"}]), \
             patch.object(manager.subprocess, "run", return_value=SimpleNamespace(returncode=0)) as run:
            self.assertEqual(manager.ensure("radio", "fixture-output", 27)["peer"], "3:123")
            command = run.call_args.args[0]
            self.assertIn("--unit=post-apollo-hifi-deck-radio",command)
            self.assertNotIn("--music-directory",command)
            self.assertNotIn("--guarded-deck-radio",command)
            self.assertEqual(command[-4:], ["--sink-node","fixture-output","--sink-serial","27"])

    def test_reopen_reuses_managed_player_and_does_not_replace_unknown_owner(self):
        for state in ("ready", "existing-unverified"):
            with patch.object(manager, "inspect", return_value={"state":state}), \
                 patch.object(manager.subprocess, "run") as run:
                self.assertEqual(manager.ensure("radio","output",7)["state"],state)
                run.assert_not_called()

    def test_deck_out_only_starts_fresh_library_without_a_hardware_target(self):
        folder = Path(__file__).resolve().parent
        ready = {"state": "ready", "peer": "7:23"}
        with patch.object(manager, "runtime", return_value=Path("/tmp/test")), \
             patch.object(manager, "inspect", side_effect=[{"state": "idle"}, ready]), \
             patch.object(manager, "process_command", return_value=["python", "--deck-out"]), \
             patch.object(manager.subprocess, "run", return_value=SimpleNamespace(returncode=0)) as run:
            self.assertEqual(manager.ensure("library", None, None, str(folder), deck_out=True), ready)
            command = run.call_args.args[0]
            self.assertIn("--unit=post-apollo-hifi-library", command)
            self.assertIn("--deck-out", command)
            self.assertNotIn("--sink-node", command)
            self.assertNotIn("--sink-serial", command)
        for state in ("ready", "starting", "existing-unverified"):
            with patch.object(manager, "inspect", return_value={"state": state}), \
                 patch.object(manager.subprocess, "run") as run:
                with self.assertRaisesRegex(RuntimeError, "Existing Library left untouched"):
                    manager.ensure("library", None, None, str(folder), deck_out=True)
                run.assert_not_called()
        with self.assertRaisesRegex(RuntimeError, "new dedicated Library"):
            manager.ensure("radio", None, None, deck_out=True)

    def test_restart_only_signals_exact_radio_owner_and_preserves_output(self):
        peer = {"state": "ready", "peer": "311:510"}
        script = manager.MEDIA / manager.PROFILES["radio"][2]
        command = ["/usr/bin/python3", "-B", str(script), "--run",
                   "--sink-node", "test.sink", "--sink-serial", "74"]
        with patch.object(manager, "runtime", return_value=Path("/tmp/test")),              patch.object(manager, "inspect", side_effect=[peer, peer, {"state":"idle"}]) as inspect,              patch.object(manager, "process_command", return_value=command),              patch.object(manager.os.path, "lexists", return_value=False),              patch.object(manager.os, "pidfd_open", return_value=30) as open_fd,              patch.object(manager.os, "close"),              patch.object(manager.select, "select", side_effect=[([],[],[]),([30],[],[])]),              patch.object(manager.signal, "pidfd_send_signal") as stop,              patch("dedicated_hifi_owner.selected_sink") as sink,              patch.object(manager, "ensure", return_value={"state":"ready","peer":"312:511"}) as launch:
            self.assertEqual(manager.restart_radio("311:510")["peer"], "312:511")
            open_fd.assert_called_once_with(311)
            stop.assert_called_once_with(30, manager.signal.SIGTERM)
            launch.assert_called_once_with("radio", "test.sink", 74)
            self.assertEqual(sink.call_args.args[1:], ("test.sink", 74))
            self.assertTrue(all(call.args == ("radio",) for call in inspect.call_args_list))

    def test_restart_rejects_stale_ticket_without_signalling(self):
        with patch.object(manager,"runtime",return_value=Path("/tmp/test")),              patch.object(manager,"inspect",return_value={"state":"ready","peer":"311:511"}),              patch.object(manager.signal,"pidfd_send_signal") as stop:
            with self.assertRaisesRegex(RuntimeError,"PLAYER CHANGED"):
                manager.restart_radio("311:510")
            stop.assert_not_called()

    def test_restart_rejects_unavailable_output_before_stopping(self):
        script = manager.MEDIA / manager.PROFILES["radio"][2]
        command = ["/usr/bin/python3", "-B", str(script), "--run",
                   "--sink-node", "test.sink", "--sink-serial", "74"]
        with patch.object(manager,"runtime",return_value=Path("/tmp/test")),              patch.object(manager,"inspect",return_value={"state":"ready","peer":"311:510"}),              patch.object(manager,"process_command",return_value=command),              patch("dedicated_hifi_owner.selected_sink",side_effect=RuntimeError("missing output")),              patch.object(manager.signal,"pidfd_send_signal") as stop:
            with self.assertRaisesRegex(RuntimeError,"missing output"):
                manager.restart_radio("311:510")
            stop.assert_not_called()

    def test_radio_and_library_have_distinct_profiles_and_outputs_are_validated(self):
        self.assertEqual(set(manager.PROFILES), {"radio", "library", "optical"})
        self.assertEqual(len({profile[0] for profile in manager.PROFILES.values()}), 3)
        self.assertEqual(len({profile[1] for profile in manager.PROFILES.values()}), 3)
        self.assertEqual(manager.PROFILES["library"][2:], ("dedicated_hifi_owner.py", "local-mpd"))
        self.assertEqual(manager.PROFILES["optical"][2:], ("dedicated_hifi_owner.py", "local-mpd"))
        self.assertEqual(manager.PROFILES["radio"][2:], ("dedicated_deck_radio_owner.py", "radio-browser"))
        with self.assertRaises(RuntimeError):
            manager.ensure("radio","--invalid/sink",1)
        with self.assertRaises(RuntimeError):
            manager.ensure("radio","sink",1,"/tmp/forbidden-library-arg")


if __name__ == "__main__":
    unittest.main()
