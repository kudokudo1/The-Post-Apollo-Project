import json
import os
from pathlib import Path
import subprocess
import sys
import time
import unittest

WORKER = Path(__file__).resolve().parents[2] / "services/system/baseline_worker.py"

def launch(count=5, interval=100, gap=1000, opt_in=True):
    env = dict(os.environ)
    env.pop("POST_APOLLO_BASELINE_PILOT", None)
    if opt_in:
        env["POST_APOLLO_BASELINE_PILOT"] = "DISPOSABLE_ONLY"
    return subprocess.Popen([sys.executable, "-B", str(WORKER), "--interval-ms", str(interval),
                             "--count", str(count), "--max-gap-ms", str(gap)],
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            text=True, env=env)

def finish(p):
    # Keep stdin open during natural completion. communicate() would close it.
    p.wait(timeout=10)
    out, err = p.stdout.read(), p.stderr.read()
    return out, err

class PersistentBaselineTests(unittest.TestCase):
    def test_refuses_unapproved_or_unbounded_sessions(self):
        for args in ({"opt_in":False}, {"count":601}, {"interval":10},
                     {"count":600,"interval":1000}, {"gap":50}):
            with launch(**args) as p:
                out,err=finish(p)
                self.assertNotEqual(p.returncode,0)
                self.assertEqual(out,"")

    def test_single_process_repeated_samples(self):
        with launch(count=8) as p:
            first=json.loads(p.stdout.readline())
            self.assertEqual(first["sequence"],1)
            self.assertIsNone(first["rates"]["cpuPercent"])
            self.assertIsNone(first["rates"]["taskCreationsPerSecond"])
            children=Path("/proc")/str(p.pid)/"task"/str(p.pid)/"children"
            self.assertEqual(children.read_text().strip(),"")
            out,err=finish(p)
            self.assertEqual(p.returncode,0,err)
            rows=[first]+[json.loads(line) for line in out.splitlines()]
            self.assertEqual([r["sequence"] for r in rows],list(range(1,9)))
            self.assertTrue(all(r["clock"]=="monotonic" for r in rows))
            self.assertTrue(all(r["atMs"]>=r["startMs"] for r in rows))
            self.assertTrue(all(b["startMs"]-a["startMs"]>=99
                                for a,b in zip(rows,rows[1:])))
            self.assertIsNotNone(rows[-1]["rates"]["cpuPercent"])
            self.assertIsNotNone(rows[-1]["rates"]["taskCreationsPerSecond"])
            print("PERSISTENT_BASELINE samples=8 collector_cpu_ms=%.3f mean_read_wall_ms=%.3f" %
                  (sum(r["collectorCpuMs"] for r in rows),
                   sum(r["collectorWallMs"] for r in rows)/len(rows)))

    def test_stop_byte_ends_worker_without_restart(self):
        with launch(count=100,interval=200) as p:
            self.assertEqual(json.loads(p.stdout.readline())["sequence"],1)
            p.stdin.write("!");p.stdin.flush()
            out,err=finish(p)
            self.assertEqual(p.returncode,0,err)
            self.assertLess(len(out.splitlines()),99)

    def test_eof_revokes_session(self):
        with launch(count=100,interval=200) as p:
            self.assertEqual(json.loads(p.stdout.readline())["sequence"],1)
            p.stdin.close()
            out,err=finish(p)
            self.assertEqual(p.returncode,0,err)
            self.assertLess(len(out.splitlines()),99)

if __name__=="__main__":
    unittest.main(verbosity=2)
