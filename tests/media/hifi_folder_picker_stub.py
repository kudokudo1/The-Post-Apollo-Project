import json, os, sys, time, signal
from urllib.parse import unquote
from pathlib import Path
counter=Path(os.environ["HIFI_PICKER_COUNTER"])
n=int(counter.read_text())+1 if counter.exists() else 1
counter.write_text(str(n))
path=os.environ["HIFI_PICKER_SELECTED" if n in (1,2) else "HIFI_PICKER_INITIAL"]
assert len(sys.argv)==3 and sys.argv[1]=="--inspect-uri" and unquote(sys.argv[2][7:])==path
if n==3:
    raise SystemExit(69)
if n==4:
    signal.signal(signal.SIGTERM,signal.SIG_IGN)
    time.sleep(0.5)
print(json.dumps({"version":1,"folder":path}),flush=True)
if n==1:
    time.sleep(0.12)
    raise SystemExit(1)
