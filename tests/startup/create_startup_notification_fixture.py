"""Disposable generated receipt fixtures; never used in production."""
import sys
from pathlib import Path
import time
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"scripts"))
from startup_overlay import StartupReport
from startup_notification_receipts import from_report, write
S=10**9
now=time.time_ns()//10**6
def ready(g,hidden=False):
    r=StartupReport(0);r.spawned(S);r.snapshot(True,100,75,2*S);r.snapshot(True,100,100,3*S,observations=[{"id":"camera","elapsedMs":0},{"id":"dock-frame","elapsedMs":1200}] if g=="a" else None)
    write(from_report(r,g*32,hidden,now))
if len(sys.argv)>1 and sys.argv[1]=="extra":
    ready("d")
else:
    ready("a");ready("b",True)
    r=StartupReport(0);r.spawned(S);r.snapshot(True,"F",100,2*S)
    write(from_report(r,"c"*32,False,now-120000))
