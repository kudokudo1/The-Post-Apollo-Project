#!/usr/bin/env python3
"""Local socketpair only: never connects to a desktop or audio service."""
import os
from pathlib import Path
import socket
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts/media"))
from hifi_owner_identity import birth_ticks, verify_socket_peer


class OwnerIdentity(unittest.TestCase):
    def test_exact_process_and_birth(self):
        pid = os.getpid()
        birth = birth_ticks(pid)
        a, b = socket.socketpair()
        with a, b:
            verify_socket_peer(a, f"{pid}:{birth}")
            for wrong in (f"{pid}:{birth + 1}", f"{pid + 1}:{birth}", "untrusted"):
                with self.assertRaises(RuntimeError):
                    verify_socket_peer(a, wrong)


if __name__ == "__main__":
    unittest.main()
