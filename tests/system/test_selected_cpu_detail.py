"""Synthetic exact procfs selected-thread / host PSI observation tests."""
import sys
import tempfile
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"services/system"))
import selected_cpu_detail as detail

class Fixture(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.root=Path(self.temp.name)
        self.now=0;self.pid=42;self.birth=500
        (self.root/"42/task").mkdir(parents=True)
        (self.root/"pressure").mkdir()
        self.pressure(100,200,300)
        self.thread(42,500,10,"quickshell",3);self.thread(43,501,9,"QSGRenderThread",3);self.thread(44,502,4,"idle",3)
        self.process(500,3)
    def tearDown(self):self.temp.cleanup()
    def clock(self):self.now+=1000;return self.now
    def fields(self,pid,birth,ticks,comm,count):
        fields=["S"]+["0"]*19;fields[11]=str(ticks);fields[17]=str(count);fields[19]=str(birth)
        return str(pid)+" ("+comm+") "+" ".join(fields)+"\n"
    def process(self,birth,count):
        (self.root/"42/stat").write_text(self.fields(42,birth,19,"quickshell",count))
    def thread(self,tid,birth,ticks,name,count):
        path=self.root/"42/task"/str(tid);path.mkdir(exist_ok=True)
        (path/"stat").write_text(self.fields(tid,birth,ticks,name,count))
    def pressure(self,cpu,memory,io):
        for name,value in (("cpu",cpu),("memory",memory),("io",io)):
            (self.root/"pressure"/name).write_text("some avg10=0 total="+str(value)+"\nfull avg10=0 total="+str(value//2)+"\n")
    def sample(self,pid=42,birth=500):
        return detail.snapshot(pid,birth,self.root,self.clock)
    def next(self):
        self.now+=200_000_000
    def result(self,a,b,pid=42,birth=500):
        return detail.summarize(a,b,pid,birth,100)
    def test_exact_interval_psi_and_thread_cpu(self):
        a=self.sample();self.next()
        self.pressure(20100,40200,60300)
        self.thread(42,500,18,"quickshell",3);self.thread(43,501,21,"QSGRenderThread",3);self.thread(44,502,4,"idle",3)
        r=self.result(a,self.sample())
        self.assertEqual(r["scope"],"host");self.assertFalse(r["cpuHostFullDefined"])
        self.assertAlmostEqual(r["pressurePercent"]["cpu"]["some"],10,places=1)
        self.assertAlmostEqual(r["pressurePercent"]["memory"]["full"],10,places=1)
        self.assertAlmostEqual(r["pressurePercent"]["io"]["some"],30,places=1)
        self.assertEqual([x["tid"] for x in r["threads"]],[43,42,44])
        self.assertEqual([x["role"] for x in r["threads"]],["RENDER NAME","MAIN","THREAD"])
        for row,expected in zip(r["threads"],(60,40,0)):self.assertAlmostEqual(row["cpuPercent"],expected,places=1)
    def test_exact_pid_and_tid_birth_retirement(self):
        a=self.sample();self.next();self.thread(43,999,1000,"new",3)
        (self.root/"42/task/44/stat").unlink()
        b=self.sample();r=self.result(a,b)
        rows={x["tid"]:x for x in r["threads"]}
        self.assertIsNone(rows[43]["cpuPercent"]);self.assertEqual(rows[43]["startTicks"],999)
        self.assertEqual(rows[44]["status"],"retired")
        self.process(999,3);r=self.result(b,self.sample())
        self.assertEqual(r["threadStatus"],"retired");self.assertEqual(r["threads"],[])
    def test_idle_and_unavailable_are_not_zero(self):
        a=self.sample(0,0);self.next();b=self.sample(0,0)
        r=self.result(a,b,0,0);self.assertEqual(r["threadStatus"],"idle");self.assertEqual(r["threads"],[])
        self.assertEqual(r["pressurePercent"]["cpu"]["some"],0)
        (self.root/"pressure/io").unlink();self.next();r=self.result(b,self.sample(0,0),0,0)
        self.assertIsNone(r["pressurePercent"]["io"]["some"])
        (self.root/"42/stat").write_text("malformed");self.assertEqual(self.sample()["threads"]["status"],"unavailable")
    def test_bounded_inventory_and_stale_gap(self):
        self.process(500,200)
        for tid in range(45,242):self.thread(tid,tid+500,1,"worker",200)
        a=self.sample();self.assertTrue(a["threads"]["bounded"]);self.assertLessEqual(len(a["threads"]["rows"]),128)
        self.now+=4_000_000_000
        r=self.result(a,self.sample());self.assertTrue(r["bounded"]);self.assertLessEqual(len(r["threads"]),32)
        self.assertTrue(any(x["tid"]==42 for x in r["threads"]))
        self.assertTrue(all(x["cpuPercent"] is None for x in r["threads"]))
        self.assertIsNone(r["pressurePercent"]["cpu"]["some"])
        self.assertIsNone(r["intervalMs"])

if __name__=="__main__":unittest.main()
