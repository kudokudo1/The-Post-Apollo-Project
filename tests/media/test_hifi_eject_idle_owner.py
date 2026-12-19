#!/usr/bin/env python3
"""Safe recovery tests; no actual media process receives a signal."""
import os
from pathlib import Path
import socket
import sys
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
import hifi_eject_idle_owner as recovery


class Recovery(unittest.TestCase):
    def verify_fixture(self, state, length):
        left, right = socket.socketpair()
        with left, right:
            right.sendall(f"OK MPD 0.24.0\nstate: {state}\nplaylistlength: {length}\nOK\n".encode())
            class Connection:
                def __enter__(self): return self
                def __exit__(self, *args): pass
                def connect(self, endpoint): pass
                def __getattr__(self, name): return getattr(left, name)
            with patch.object(recovery.socket, "socket", return_value=Connection()):
                recovery.verify_empty_queue(Path("unused"), os.getpid())
            self.assertEqual(right.recv(128), b"status\n")

    def test_legacy_profiles_do_not_require_a_trial_flag(self):
        combined = ["--guarded-deck-radio"]
        self.assertEqual(recovery.legacy_sources(combined),
                         {"local-mpd", "radio-browser", "direct-stream"})
        self.assertEqual(recovery.legacy_sources([]), {"local-mpd"})

    def test_only_stopped_empty_player_is_eligible(self):
        self.verify_fixture("stop", 0)
        for state in ("play", "pause"):
            with self.assertRaisesRegex(RuntimeError, "NOT STOPPED"):
                self.verify_fixture(state, 0)
        with self.assertRaisesRegex(RuntimeError, "QUEUE IS NOT EMPTY"):
            self.verify_fixture("stop", 1)

    def test_managed_update_requires_exact_running_managed_peer(self):
        with patch.object(recovery, "inspect_managed", return_value={"state": "ready", "peer": "10:1"}) as inspect:
            recovery.verify_managed_identity("10:1")
            inspect.assert_called_once_with("library")
            with self.assertRaisesRegex(RuntimeError, "PLAYER CHANGED"):
                recovery.verify_managed_identity("11:1")
        with patch.object(recovery, "inspect_managed", return_value={"state": "existing-unverified", "peer": "10:1"}):
            with self.assertRaisesRegex(RuntimeError, "PLAYER CHANGED"):
                recovery.verify_managed_identity("10:1")

    def test_managed_update_requires_observed_idle_and_missing_folder_support(self):
        idle = {"loaded": None, "session": {"observed": True, "state": "unloaded"}}
        recovery.verify_idle_snapshot(idle, managed=True)
        for state in ("play", "pause", "unavailable"):
            with self.assertRaisesRegex(RuntimeError, "BUSY OR MEDIA IS LOADED"):
                recovery.verify_idle_snapshot({"session": {"observed": True, "state": state}}, managed=True)
        with self.assertRaisesRegex(RuntimeError, "BUSY OR MEDIA IS LOADED"):
            recovery.verify_idle_snapshot(dict(idle, loaded={"ref": {}}), managed=True)
        with self.assertRaisesRegex(RuntimeError, "NOT VERIFIED"):
            recovery.verify_idle_snapshot({"session": {"observed": False, "state": "stop"}}, managed=True)
        with self.assertRaisesRegex(RuntimeError, "ALREADY CURRENT"):
            recovery.verify_idle_snapshot(dict(idle, libraryFolder={"state": "ready"}), managed=True)

    def test_managed_player_that_starts_after_probe_receives_no_signal(self):
        path = Path("unused")
        with patch.object(recovery, "candidate", side_effect=[(10, "10:1:25:2"), RuntimeError("PLAYER IS NOT STOPPED")]) as observe, \
             patch.object(recovery.os, "pidfd_open", return_value=90), \
             patch.object(recovery.os, "close"), \
             patch.object(recovery.select, "select", return_value=([], [], [])), \
             patch.object(recovery.signal, "pidfd_send_signal") as signal:
            with self.assertRaisesRegex(RuntimeError, "NOT STOPPED"):
                recovery.eject(path, "10:1:25:2", "10:1")
            self.assertEqual([record.args for record in observe.call_args_list], [(path,"10:1"), (path,"10:1")])
            signal.assert_not_called()

    def test_old_or_replaced_receipt_sends_no_signal(self):
        path = Path("unused")
        with patch.object(recovery, "candidate", return_value=(10, "10:1:25:2")), \
             patch.object(recovery.os, "pidfd_open") as openpid, \
             patch.object(recovery.signal, "pidfd_send_signal") as signal:
            with self.assertRaisesRegex(RuntimeError, "PLAYER CHANGED"):
                recovery.eject(path, "11:1:25:2")
            openpid.assert_not_called()
            signal.assert_not_called()
        with patch.object(recovery, "candidate", side_effect=[(10, "10:1:25:2"), (11, "11:1:25:2")]), \
             patch.object(recovery.os, "pidfd_open", return_value=90), \
             patch.object(recovery.os, "close"), \
             patch.object(recovery.select, "select", return_value=([], [], [])), \
             patch.object(recovery.signal, "pidfd_send_signal") as signal:
            with self.assertRaisesRegex(RuntimeError, "PLAYER CHANGED"):
                recovery.eject(path, "10:1:25:2")
            signal.assert_not_called()

    def test_approved_owner_gets_graceful_signal_only(self):
        path = Path("unused")
        with patch.object(recovery, "candidate", return_value=(10, "10:1:25:2")), \
             patch.object(recovery.os, "pidfd_open", return_value=90), \
             patch.object(recovery.os, "close") as close, \
             patch.object(recovery.select, "select", side_effect=[([], [], []), ([90], [], [])]), \
             patch.object(recovery.os.path, "lexists", return_value=False), \
             patch.object(recovery, "dedicated_lock", side_effect=RuntimeError("NO DEDICATED PLAYER HOLDS THE LOCK")), \
             patch.object(recovery.signal, "pidfd_send_signal") as signal:
            recovery.eject(path, "10:1:25:2")
            signal.assert_called_once_with(90, recovery.signal.SIGTERM)
            close.assert_called_once_with(90)


if __name__ == "__main__":
    unittest.main()
