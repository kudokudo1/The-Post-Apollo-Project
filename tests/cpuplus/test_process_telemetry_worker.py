"""Disposable protocol tests; no production worker launch or control actions."""
import json
import math
import os
import re
import statistics
import time
from pathlib import Path
import selectors
import subprocess
import sys
import unittest
from unittest.mock import patch
import importlib.util

ROOT = Path(__file__).resolve().parents[2]
WORKER = ROOT / "services/system/process_telemetry_worker.py"
spec = importlib.util.spec_from_file_location("worker", WORKER)
worker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(worker)


class ProtocolTests(unittest.TestCase):
    def setUp(self):
        self.child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)"])
        self.addCleanup(self.stop, self.child)
        self.proc = subprocess.Popen([sys.executable, "-u", str(WORKER)],
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.PIPE)
        self.addCleanup(self.stop, self.proc)
        self.birth = worker.stat_fields(self.child.pid)[0]
        self.item = {"pid": self.child.pid, "startTicks": self.birth, "comm": "fixture", "fallbackCpu": 7}

    @staticmethod
    def stop(proc):
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=3)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait(timeout=3)
        for stream in (proc.stdin, proc.stdout, proc.stderr):
            if stream:
                stream.close()

    def ask(self, request):
        self.proc.stdin.write(json.dumps(request).encode() + b"\n")
        self.proc.stdin.flush()
        with selectors.DefaultSelector() as ready:
            ready.register(self.proc.stdout, selectors.EVENT_READ)
            self.assertTrue(ready.select(5), "bounded reply wait")
        reply = json.loads(self.proc.stdout.readline(worker.MAX_REPLY + 1))
        self.assertEqual(reply["v"], 1)
        return reply

    def request(self, seq, items=None, kind="mini"):
        return {"v": 1, "id": seq, "kind": kind, "items": [self.item] if items is None else items}

    def test_repeated_real_observations_and_birth_rejection(self):
        pid = self.proc.pid
        a = self.ask(self.request(1))
        b = self.ask(self.request(2))
        self.assertEqual(self.proc.pid, pid)
        for reply, seq in ((a, 1), (b, 2)):
            self.assertTrue(reply["ok"])
            self.assertEqual(reply["id"], seq)
            self.assertEqual(len(reply["rows"]), 1)
            self.assertEqual(reply["unavailable"], [])
            row = reply["rows"][0]
            self.assertEqual(row["pid"], self.child.pid)
            self.assertEqual(row["startTicks"], self.birth)
            self.assertEqual(row["fallbackCpu"], 7)
            self.assertGreaterEqual(row["ageSeconds"], 0)
            self.assertGreaterEqual(reply["durationNs"], 0)
        self.assertGreaterEqual(b["rows"][0]["ticks"], a["rows"][0]["ticks"])
        stale = self.ask(self.request(3, [{**self.item, "startTicks": self.birth + 1}]))
        self.assertTrue(stale["ok"])
        self.assertEqual(stale["rows"], [])
        self.assertEqual(stale["unavailable"][0]["reason"], "birth-mismatch")
        self.assertFalse(self.ask(self.request(3))["ok"])
        self.assertTrue(self.ask(self.request(4, []))["ok"])
        self.assertIsNone(self.child.poll())

    def test_invalid_batches_do_not_poison_next_request(self):
        for request in (self.request(1, [self.item, self.item]), self.request(1, kind="kill"),
                        self.request(1, [{**self.item, "pid": True}]),
                        self.request(1, [{**self.item, "startTicks": 0}]),
                        self.request(1, [{**self.item, "path": "/etc/passwd"}]),
                        self.request(1, [{**self.item, "fallbackCpu": 101}]),
                        self.request(1, [self.item] * (worker.MAX_ROWS + 1))):
            self.assertFalse(self.ask(request)["ok"])
        self.assertTrue(self.ask(self.request(1))["ok"])

    def test_actual_legacy_mini_parity_and_reuse(self):
        # Decode the actual current QML-embedded Python, not a duplicate.
        source = (ROOT / "services/system/ProcessTelemetry.qml").read_text()
        block = source.split("    function miniProbeScript() {", 1)[1].split(
            "    function refreshMiniProbe(", 1)[0]
        lines = block.strip().splitlines()
        self.assertEqual(lines[-1].strip(), "}")
        parts = []
        for line in lines[:-1]:
            match = re.fullmatch(r'\s*(?:return|\+)\s*("(?:[^"\\]|\\.)*");?\s*', line)
            self.assertIsNotNone(match, "unexpected legacy producer source")
            parts.append(json.loads(match.group(1)))
        legacy_script = "".join(parts)
        child = subprocess.Popen(
            [sys.executable, "-u", "-c", "import time; print('ready'); time.sleep(60)"],
            stdout=subprocess.PIPE)
        self.addCleanup(self.stop, child)
        with selectors.DefaultSelector() as ready:
            ready.register(child.stdout, selectors.EVENT_READ)
            self.assertTrue(ready.select(5))
        self.assertEqual(child.stdout.readline(), b"ready\n")
        item = {"pid": child.pid, "startTicks": worker.stat_fields(child.pid)[0],
                "comm": "parity", "fallbackCpu": 7}
        def legacy(items):
            started = time.perf_counter_ns()
            result = subprocess.run([sys.executable, "-c", legacy_script, json.dumps(items)],
                                    capture_output=True, text=True, timeout=5, check=True)
            return json.loads(result.stdout), time.perf_counter_ns() - started

        # Bracket each persistent read with legacy reads. Counters may move.
        legacy_ns, persistent_ns = [], []
        pid = self.proc.pid
        for seq in range(1, 13):
            before, elapsed = legacy([item])
            started = time.perf_counter_ns()
            reply = self.ask(self.request(seq, [item]))
            persistent_ns.append(time.perf_counter_ns() - started)
            after, _ = legacy([item])
            legacy_ns.append(elapsed)
            self.assertTrue(reply["ok"])
            self.assertEqual(reply["unavailable"], [])
            self.assertEqual(len(before), 1)
            self.assertEqual(len(after), 1)
            self.assertEqual(len(reply["rows"]), 1)
            a, b, c = before[0], reply["rows"][0], after[0]
            self.assertEqual(set(a), set(b))
            for prefix in ("cpu", "rss", "io"):
                begin, end = prefix + "ReadStartUs", prefix + "ReadEndUs"
                for row in (a, b, c):
                    self.assertIs(type(row[begin]), int)
                    self.assertLessEqual(row[begin], row[end])
                self.assertLessEqual(a[end], b[begin])
                self.assertLessEqual(b[end], c[begin])
            for key in ("pid", "startTicks", "comm", "tickRate", "fallbackCpu"):
                self.assertEqual(a[key], b[key], key)
                self.assertEqual(b[key], c[key], key)
            for key in ("ticks", "read", "write", "rss"):
                self.assertEqual(a[key] is None, b[key] is None, key)
                self.assertEqual(b[key] is None, c[key] is None, key)
                if b[key] is not None:
                    self.assertLessEqual(min(a[key], c[key]), b[key], key)
                    self.assertLessEqual(b[key], max(a[key], c[key]), key)
            self.assertEqual(a["mem"] is None, b["mem"] is None)
            self.assertEqual(b["mem"] is None, c["mem"] is None)
            if b["mem"] is not None:
                self.assertTrue(math.isclose(b["mem"], a["mem"], rel_tol=1e-6, abs_tol=1e-6)
                                or min(a["mem"], c["mem"]) <= b["mem"] <= max(a["mem"], c["mem"]))
            self.assertLessEqual(a["ageSeconds"] - 0.02, b["ageSeconds"])
            self.assertLessEqual(b["ageSeconds"], c["ageSeconds"] + 0.02)
            self.assertEqual(b["elapsed"], worker.elapsed_text(b["ageSeconds"]))
            self.assertEqual(self.proc.pid, pid)
        stale = {**item, "startTicks": item["startTicks"] + 1}
        legacy_rows, _ = legacy([stale])
        reply = self.ask(self.request(13, [stale]))
        self.assertEqual(legacy_rows, [])
        self.assertTrue(reply["ok"])
        self.assertEqual(reply["rows"], [])
        self.assertEqual(reply["unavailable"][0]["reason"], "birth-mismatch")
        self.assertIsNone(child.poll())
        print("MINI_LEGACY_PARITY " + json.dumps({
            "trials": 12, "legacyMedianNs": statistics.median(legacy_ns),
            "persistentMedianNs": statistics.median(persistent_ns),
            "workerLaunches": 1, "legacyLaunches": 25,
            "parity": "PASS"}), flush=True)

    def test_exit_is_unavailable_not_zero(self):
        self.child.terminate()
        self.child.wait(timeout=3)
        reply = self.ask(self.request(1))
        self.assertTrue(reply["ok"])
        self.assertEqual(reply["rows"], [])
        self.assertEqual(reply["unavailable"][0]["reason"], "unavailable")

    def test_eof_and_restart(self):
        self.assertTrue(self.ask(self.request(1))["ok"])
        self.proc.stdin.close()
        self.assertEqual(self.proc.wait(timeout=5), 0)
        self.proc = subprocess.Popen([sys.executable, "-u", str(WORKER)],
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                     stderr=subprocess.PIPE)
        self.addCleanup(self.stop, self.proc)
        self.assertTrue(self.ask(self.request(1))["ok"])

    def test_oversize_framing_closes_without_reply(self):
        self.proc.stdin.write(b" " * (worker.MAX_LINE + 1))
        self.proc.stdin.flush()
        self.assertEqual(self.proc.wait(timeout=5), 2)
        self.assertEqual(self.proc.stdout.read(), b"")


class ObservationTests(unittest.TestCase):
    def test_denied_and_missing_counters_stay_null(self):
        with patch.object(worker, "read_text", side_effect=PermissionError):
            self.assertEqual(worker.observed_values("/proc/2/io", ("read_bytes", "write_bytes")),
                             {"read_bytes": None, "write_bytes": None})
        with patch.object(worker, "read_text", return_value="read_bytes: 0\nread_bytes: 9\n"):
            self.assertEqual(worker.observed_values("/proc/2/io", ("read_bytes", "write_bytes")),
                             {"read_bytes": 0, "write_bytes": None})

    def test_identity_changes_during_read(self):
        item = {"pid": 123, "startTicks": 7, "comm": "fixture"}
        with patch.object(worker, "stat_fields", side_effect=[(7, 0), (8, 0)]), \
             patch.object(worker, "observed_values", side_effect=lambda path, keys: dict.fromkeys(keys)), \
             patch.object(worker, "read_text", return_value="100 0"):
            rows, unavailable = worker.collect_mini([item])
        self.assertEqual(rows, [])
        self.assertEqual(unavailable[0]["reason"], "birth-mismatch")


if __name__ == "__main__":
    unittest.main()
