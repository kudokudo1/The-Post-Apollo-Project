#!/usr/bin/env python3
"""Synthetic arithmetic checks for the read-only GitW memory trial."""
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from gitw_memory_qualification import summarize, metrics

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
