"""Exercise the actual embedded SystemTelemetry census, without touching host tasks."""
import ast
import json
import math
import os
import subprocess
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
SOURCE = (ROOT / "services/system/SystemTelemetry.qml").read_text()
LINE = next(line.strip() for line in SOURCE.splitlines()
            if line.strip().startswith('return "import glob'))
SCRIPT = json.loads(LINE[len("return "):-1])
TREE = ast.parse(SCRIPT)
FUNCTIONS = ast.Module(body=[node for node in TREE.body
                            if isinstance(node, ast.FunctionDef)
                            and node.name in ("read_text", "ps_rows", "human_bytes", "contributor")],
                       type_ignores=[])
NS = {"os": os, "subprocess": subprocess, "math": math}
exec(compile(FUNCTIONS, "<SystemTelemetry census>", "exec"), NS)
CENSUS = NS["ps_rows"]


class CensusTests(unittest.TestCase):
    def test_bad_row_cannot_hide_later_large_apps(self):
        raw = "\n".join([
            "11 0.0 0.1 27648 firewalld",
            "12 corrupt 0.1 1024 malformed",
            "13 7.0 19.0 6291456 /usr/bin/quickshell",
            "14 0.1 2.0 655360 postgres: worker with spaces",
            "15 NaN 0.1 10 bad",
            "16 0.1 0.1 -4 bad",
            "17 1.0 4.0 1310720 brave --type=renderer",
            "18 0.0 0.0 0 vanished",
        ])
        def permission(pid, sig):
            assert sig == 0
            if pid == 14:
                raise PermissionError()
            if pid == 18:
                raise ProcessLookupError()
        def name(path):
            return {"/proc/11/comm": "firewalld",
                    "/proc/13/comm": "quickshell",
                    "/proc/14/comm": "postgres worker",
                    "/proc/17/comm": ""}.get(path, "")
        with patch.object(subprocess, "run", return_value=subprocess.CompletedProcess([], 0, raw)) as run, \
             patch.object(os, "kill", side_effect=permission), \
             patch.object(os, "getpid", return_value=999), \
             patch.dict(NS, {"read_text": name}):
            rows = CENSUS()
        self.assertEqual([row["pid"] for row in rows], [11, 13, 14, 17])
        self.assertEqual(rows[2]["name"], "postgres worker")
        self.assertFalse(rows[2]["killable"])
        self.assertEqual(rows[1]["rss"], 6 * 1024**3)
        self.assertEqual(rows[3]["name"], "brave")
        self.assertEqual(rows[2]["args"], "postgres: worker with spaces")
        self.assertEqual(run.call_count, 1)
        self.assertEqual(run.call_args.args[0], ["ps", "-ww", "-eo", "pid=,pcpu=,pmem=,rss=,args="])
        self.assertEqual(run.call_args.kwargs["env"]["LC_ALL"], "C")
        # Execute the actual consumer list expression, not a duplicate sort.
        assignment = next(n for n in TREE.body if isinstance(n, ast.Assign)
                          and any(isinstance(t, ast.Name) and t.id == "mem_contributors"
                                  for t in n.targets))
        ns = dict(NS, ps1=rows, demand={"MEMORY"})
        exec(compile(ast.Module(body=[assignment], type_ignores=[]), "<memory rows>", "exec"), ns)
        self.assertEqual([r["pid"] for r in ns["mem_contributors"]], [13, 17, 14, 11])

    def test_failed_ps_does_not_publish_partial_stdout(self):
        with patch.object(subprocess, "run", return_value=subprocess.CompletedProcess([], 1, "11 0 0 4 test")):
            self.assertEqual(CENSUS(), [])
        with patch.object(subprocess, "run", side_effect=subprocess.TimeoutExpired("ps", 2)):
            self.assertEqual(CENSUS(), [])

    @unittest.skipUnless(os.path.isdir("/proc/self"), "Linux procfs required")
    def test_real_process_name_with_spaces(self):
        import sys
        child = subprocess.Popen([sys.executable, "-c",
            'import ctypes,time; assert ctypes.CDLL(None).prctl(15,b"space name",0,0,0)==0; print("ready",flush=True); time.sleep(20)'],
            stdout=subprocess.PIPE, text=True)
        try:
            self.assertEqual(child.stdout.readline().strip(), "ready")
            old = subprocess.check_output(["ps", "-p", str(child.pid),
                "-o", "pid=,comm=,pcpu=,pmem=,rss=,args="], text=True)
            with self.assertRaises(ValueError):
                float(old.strip().split(None, 5)[2])
            row = next(row for row in CENSUS() if row["pid"] == child.pid)
            self.assertEqual(row["name"], "space name")
            self.assertGreater(row["rss"], 0)
        finally:
            child.terminate()
            child.wait(timeout=5)
            child.stdout.close()


if __name__ == "__main__":
    unittest.main(verbosity=2)
