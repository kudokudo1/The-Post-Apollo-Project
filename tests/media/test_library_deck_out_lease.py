#!/usr/bin/env python3
"""Private socket protocol witness; never creates an audio device or player."""
import json
import os
from pathlib import Path
import socketserver
import subprocess
import sys
import tempfile
import threading
import unittest

SCRIPTS = Path(__file__).resolve().parents[2] / "scripts/media"
sys.path.insert(0, str(SCRIPTS))
from hifi_owner_identity import birth_ticks


class DeckOutLeaseTest(unittest.TestCase):
    def test_shell_pipe_eof_releases_exact_ticket_without_reattach(self):
        events = []
        renewed = threading.Event()

        class Host(socketserver.StreamRequestHandler):
            def handle(self):
                message = json.loads(self.rfile.readline())
                args = message["args"]
                events.append(args)
                if args["action"] == "renew":
                    renewed.set()
                self.wfile.write(json.dumps({"version": 1, "ok": True, "result":
                    {"state": "linked", "socket": "receiver:in-1"}}).encode() + b"\n")

        with tempfile.TemporaryDirectory(prefix="deckout-shell-test.") as root:
            directory = Path(root) / "post-apollo-media"
            directory.mkdir(mode=0o700)
            with socketserver.UnixStreamServer(str(directory / "owned-hifi.sock"), Host) as server:
                thread = threading.Thread(target=server.serve_forever, daemon=True)
                thread.start()
                pid = os.getpid()
                command = [sys.executable, "-B", str(SCRIPTS / "hifi_deck_out_lease.py"),
                           f"{pid}:{birth_ticks(pid)}", "receiver:in-1"]
                try:
                    with subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                          env={**os.environ, "XDG_RUNTIME_DIR": root}) as child:
                        assert child.stdin is not None
                        self.assertTrue(renewed.wait(4), events)
                        child.stdin.close()
                        self.assertEqual(child.wait(timeout=3), 0)
                    self.assertEqual([row["action"] for row in events], ["attach", "renew", "release"])
                    self.assertEqual(len({row["ticket"] for row in events}), 1)
                    self.assertEqual(events[0]["socket"], "receiver:in-1")
                finally:
                    server.shutdown()
                    thread.join(timeout=2)


if __name__ == "__main__":
    unittest.main()
