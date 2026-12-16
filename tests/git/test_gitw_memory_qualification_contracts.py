#!/usr/bin/env python3
"""Synthetic arithmetic checks for the read-only GitW memory trial."""
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from gitw_memory_qualification import summarize, metrics, sampled_peak, opening_window, PAGES

def case(before, opened, after, initial):
    return summarize({"Pss": before}, {"Pss": opened}, {"Pss": after}, {"Pss": initial})["Pss"]

assert case(200,1000,280,200)["recoveredPercent"] == 90
assert case(200,1000,200,200)["recoveredPercent"] == 100
assert case(200,1000,1100,200)["recoveredPercent"] == -12.5
assert case(200,100,100,200)["recoveredPercent"] is None
assert case(200,200,200,200)["recoveredPercent"] is None
assert case(200,1000,180,200)["recoveredPercent"] == 102.5
assert case(280,1000,300,200)["driftFromInitialKiB"] == 100
assert case(200,1000,280,200)["retainedIncrementKiB"] == 80
record={"memoryKiB":{"Pss":200,"Rss":300,"SwapPss":10},
        "privateResidentKiB":120,"pssPlusSwapPssKiB":210}
assert metrics(record)=={"Pss":200,"Rss":300,"PrivateResident":120,"PssPlusSwapPss":210,"SwapPss":10}
print("GitW memory qualification arithmetic: PASS")

assert len(PAGES)==6 and "blame" in PAGES
assert sampled_peak([{"Pss":20,"Rss":50},{"Pss":30,"Rss":40}])=={"Pss":30,"Rss":50}
class FakeClock:
    def __init__(self): self.now=0.0
    def __call__(self): return self.now
clock=FakeClock()
def ready(timeout):
    clock.now += min(timeout, 2.5-clock.now)
    return clock.now>=2.5
samples, elapsed=opening_window(lambda start: {"Pss": int(clock.now*10)},ready,clock)
assert elapsed==2.5 and len(samples)==3 and sampled_peak(samples)=={"Pss":20}
clock=FakeClock()
def never_ready(timeout):
    clock.now+=timeout
    return False
try:
    opening_window(lambda start: {"Pss":1},never_ready,clock,limit=3)
except ValueError:
    assert clock.now==3
else:
    raise AssertionError("expected bounded timeout")
print("GitW opening-window sampling: PASS")

# Combined-policy evidence uses only allowlisted exact enabled flags.
from gitw_memory_qualification import launch_flags, validate_launch_policy, RETIREMENT_FLAGS, PROGRESSIVE_FLAGS
raw = b"UNRELATED=secret\x00" + b"\x00".join((key+"=1").encode() for key in RETIREMENT_FLAGS+PROGRESSIVE_FLAGS)
flags = launch_flags(raw)
assert all(flags.values()) and "UNRELATED" not in flags
validate_launch_policy("combined-candidate", flags)
validate_launch_policy("production", launch_flags(b""))
def disabled(keys):
    return b"\x00".join((key + "=0").encode() for key in keys)
validate_launch_policy("legacy", launch_flags(disabled(RETIREMENT_FLAGS + PROGRESSIVE_FLAGS)))
validate_launch_policy("retirement-candidate", launch_flags(disabled(PROGRESSIVE_FLAGS)))
try:
    validate_launch_policy("legacy", flags)
except ValueError:
    pass
else:
    raise AssertionError("mismatched policy accepted")
print("GitW combined launch policy evidence: PASS")
