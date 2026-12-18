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

    def test_radio_and_library_have_distinct_profiles_and_outputs_are_validated(self):
        self.assertEqual(len(set(manager.PROFILES.values())), 2)
        self.assertNotEqual(manager.PROFILES["radio"][1],manager.PROFILES["library"][1])
        with self.assertRaises(RuntimeError):
            manager.ensure("radio","--invalid/sink",1)
        with self.assertRaises(RuntimeError):
            manager.ensure("radio","sink",1,"/tmp/forbidden-library-arg")


if __name__ == "__main__":
    unittest.main()
