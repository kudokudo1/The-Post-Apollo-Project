import importlib.util
from pathlib import Path
import tempfile
import time
import unittest
import math

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("baseline", ROOT / "services/system/baseline_reader.py")
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)

class BaselineTests(unittest.TestCase):
    def test_guest_ticks_not_double_counted(self):
        cpu,tasks=reader.parse_stat("cpu 100 20 30 400 10 5 6 7 99 99\nprocesses 123\n")
        self.assertEqual(cpu,(100,20,30,400,10,5,6,7))
        self.assertEqual(tasks,123)

    def test_memory_missing_not_zero(self):
        m=reader.parse_memory("MemTotal: 1000 kB\nMemAvailable: 250 kB\nSwapTotal: 0 kB\nSwapFree: 0 kB\n")
        self.assertEqual(m["memoryPercent"],75)
        self.assertEqual(m["availableBytes"],256000)
        self.assertIsNone(m["swapPercent"])
        self.assertFalse(m["swapActive"])
        self.assertIsNone(reader.parse_memory("MemTotal: 1000 kB\n")["memoryPercent"])
        self.assertIsNone(reader.parse_memory("MemTotal: 1000 kB\nMemAvailable: 2000 kB\n")["memoryPercent"])

    def test_pressure_missing_and_malformed(self):
        self.assertEqual(reader.parse_pressure("some avg10=0.5 total=120\nfull total=bad\n"),
                         {"someTotalUs":120,"fullTotalUs":None})

    def test_direct_reads_and_interval_rates(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d)
            (root/"pressure").mkdir()
            (root/"stat").write_text("cpu 100 0 0 100 0 0 0 0\nprocesses 1000\n")
            (root/"meminfo").write_text("MemTotal: 1000 kB\nMemAvailable: 500 kB\n")
            (root/"pressure/memory").write_text("some total=100000\n")
            a=reader.sample(root,iter([0,1000000]).__next__)
            (root/"stat").write_text("cpu 125 0 0 175 0 0 0 0\nprocesses 1040\n")
            (root/"pressure/memory").write_text("some total=200000\n")
            b=reader.sample(root,iter([1000000000,1001000000]).__next__)
            rates=reader.rates(a,b,1500)
            self.assertEqual(rates["cpuPercent"],25)
            self.assertEqual(rates["taskCreationsPerSecond"],40)
            self.assertEqual(rates["pressurePercent"]["memory"]["some"],10)
            self.assertIsNone(rates["pressurePercent"]["io"]["some"])
            self.assertIsNone(reader.rates(a,b,500)["cpuPercent"])
            self.assertIsNone(reader.rates(b,a,1500)["taskCreationsPerSecond"])
            self.assertIsNone(reader.rates(b,b,1500)["cpuPercent"])
            self.assertIsNone(reader.rates(a,None,1500)["cpuPercent"])
            (root/"stat").write_text("cpu 1 0 0 1 0 0 0 0\nprocesses 1\n")
            c=reader.sample(root,iter([2000000000,2001000000]).__next__)
            self.assertIsNone(reader.rates(b,c,1500)["cpuPercent"])
            self.assertIsNone(reader.rates(b,c,1500)["taskCreationsPerSecond"])

    @unittest.skipUnless(Path("/proc/stat").is_file(),"Linux procfs required")
    def test_live_bounded_cost(self):
        durations=[]
        cpu_start=time.process_time_ns()
        for _ in range(20):
            a=reader.sample()
            self.assertIsNotNone(a["cpuTicks"])
            self.assertIsNotNone(a["tasksCreated"])
            self.assertIsNotNone(a["memory"]["memoryPercent"])
            durations.append((a["endNs"]-a["startNs"])/1e6)
        cpu_ms=(time.process_time_ns()-cpu_start)/1e6
        time.sleep(.1)
        b=reader.sample()
        rates=reader.rates(a,b,2000)
        self.assertIsNotNone(rates["cpuPercent"])
        self.assertIsNotNone(rates["taskCreationsPerSecond"])
        print("BASELINE_PILOT samples=20 mean_wall_ms=%.3f total_cpu_ms=%.3f max_wall_ms=%.3f" %
              (sum(durations)/len(durations),cpu_ms,max(durations)))

if __name__ == "__main__":
    unittest.main(verbosity=2)
