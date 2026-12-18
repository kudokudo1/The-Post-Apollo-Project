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

    def test_combined_legacy_profile_is_eligible_only_in_split_mode(self):
        combined = ["--guarded-deck-radio"]
        with self.assertRaisesRegex(RuntimeError, "ONLY BE EJECTED IN SPLIT MODE"):
            recovery.legacy_sources(combined, False)
        self.assertEqual(recovery.legacy_sources(combined, True),
                         {"local-mpd", "radio-browser", "direct-stream"})
        self.assertEqual(recovery.legacy_sources([], False), {"local-mpd"})

    def test_only_stopped_empty_player_is_eligible(self):
        self.verify_fixture("stop", 0)
        for state in ("play", "pause"):
            with self.assertRaisesRegex(RuntimeError, "NOT STOPPED"):
                self.verify_fixture(state, 0)
        with self.assertRaisesRegex(RuntimeError, "QUEUE IS NOT EMPTY"):
            self.verify_fixture("stop", 1)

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
