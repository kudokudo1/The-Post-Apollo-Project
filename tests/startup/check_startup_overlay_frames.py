"""Qualify the actual mapped GTK frame-clock witness, not progress logs alone."""
import re
import sys
from pathlib import Path
log=Path(sys.argv[1]).read_text()
frames=list(re.finditer(r"POST APOLLO STARTUP FRAME // (\d+)% // terminal=(True|False)",log))
assert "STARTUP OVERLAY UNAVAILABLE:" not in log, log
handoff=log.find("measured terminal receipt handed to Apollo")
assert handoff>=0, "Actual GTK overlay did not hand off measured terminal receipt\n"+log
assert any(40<int(f.group(1))<100 and f.group(2)=="False" and f.start()<handoff for f in frames),log
assert any(f.group(1)=="100" and f.group(2)=="True" and f.start()<handoff for f in frames),log
assert "terminal frame not presented" not in log,log
print("STARTUP_VISIBLE_PARTIAL_AND_TERMINAL_FRAME_PASS")
