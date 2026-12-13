#!/usr/bin/env python3
"""Exercise the real subreaper with disposable children, never an audio device."""
import json
import os
from pathlib import Path
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SUPERVISOR = ROOT / "scripts/hospital-dictation-custody.py"
FAKE = '''
import json, subprocess, sys, time
mode = sys.argv[1]
if mode in ("orphan", "stubborn"):
    descendant = subprocess.Popen([sys.executable, "-c",
        "import time; time.sleep(12)"], start_new_session=True,
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL)
    print(json.dumps({"pid": descendant.pid}), flush=True)
else:
    print(json.dumps({"ready": True}), flush=True)
if mode == "stubborn":
    time.sleep(12)
elif mode == "command":
    command = sys.stdin.readline().strip()
    if command == "STOP":
        print(json.dumps({"kind": "done"}), flush=True)
    elif command != "CANCEL":
        sys.exit(1)
'''

class CustodyTests(unittest.TestCase):
    def exercise(self, mode, command=None):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            supervisor = root / SUPERVISOR.name
            shutil.copyfile(SUPERVISOR, supervisor)
            (root / "hospital-live-dictation.py").write_text(FAKE)
            p = subprocess.Popen([sys.executable, str(supervisor), mode],
                                 stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                 stderr=subprocess.PIPE, bufsize=0)
            try:
                self.assertTrue(select.select([p.stdout], [], [], 3)[0])
                first = json.loads(p.stdout.readline())
                if command == "EOF":
                    p.stdin.close()
                    p.stdin = None
                elif command == "SIGNAL":
                    p.send_signal(signal.SIGTERM)
                elif command:
                    p.stdin.write((command + "\n").encode())
                p.wait(timeout=8)
                output, errors = p.communicate(timeout=2)
                packets = [json.loads(line) for line in output.splitlines()]
                self.assertEqual(packets.count({"kind": "custody_retired"}), 1,
                                 (packets, errors))
                self.assertEqual(packets[-1], {"kind": "custody_retired"})
                if "pid" in first:
                    self.assertFalse(Path(f"/proc/{first['pid']}").exists(),
                                     "detached descendant not reaped")
                return p.returncode, packets
            finally:
                if p.poll() is None:
                    p.terminate()
                    try:
                        p.wait(timeout=8)
                    except subprocess.TimeoutExpired:
                        p.kill()
                        p.wait()
                for stream in (p.stdin, p.stdout, p.stderr):
                    if stream:
                        stream.close()

    def test_normal_completion(self):
        self.assertEqual(self.exercise("normal")[0], 0)

    def test_stop_preserves_done(self):
        code, packets = self.exercise("command", "STOP")
        self.assertEqual(code, 0)
        self.assertIn({"kind": "done"}, packets)

    def test_cancel(self):
        self.assertEqual(self.exercise("command", "CANCEL")[0], 70)

    def test_eof_cancels(self):
        self.assertEqual(self.exercise("command", "EOF")[0], 70)

    def test_detached_orphan_is_killed_and_reaped(self):
        self.assertEqual(self.exercise("orphan")[0], 70)

    def test_stubborn_original_and_detached_child(self):
        self.assertEqual(self.exercise("stubborn", "CANCEL")[0], 70)

    def test_signal_cancels_original_and_descendant(self):
        self.assertEqual(self.exercise("stubborn", "SIGNAL")[0], 70)


if __name__ == "__main__":
    unittest.main()
