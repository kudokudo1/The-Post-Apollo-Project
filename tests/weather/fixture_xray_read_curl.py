#!/usr/bin/python3
"""Synthetic provider CLI. Never performs any network I/O."""
import datetime
import json
import os
from pathlib import Path
import sys
import time
assert os.environ.get("PA_WEATHER_READ_FIXTURE") == "isolated"
assert sys.argv[-1] == "https://services.swpc.noaa.gov/json/goes/primary/xrays-6-hour.json"
counter=Path(os.environ["XDG_DATA_HOME"]) / "xray-fixture-count"
n=int(counter.read_text())+1 if counter.exists() else 1
counter.write_text(str(n))
time.sleep(.65)
t=datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
print(json.dumps([{"energy":"0.1-0.8nm","time_tag":t,"flux":1.2e-6,"satellite":19}]))
# Even a valid stdout body is not a confirmed response when the process fails.
if n == 2: sys.exit(7)
