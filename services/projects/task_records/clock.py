"""Explicit millisecond clock input; deterministic fixture default.

A caller's clock is an input, not an authority or proof of wall time.
Production host must supply its reviewed clock; no new admission here.
"""
from .TaskHierarchySqliteR3c2 import check,MAX

def mutation_time(state,clock=None,*,include_projects=True):
    records=list(state["model"]["tasks"])
    if include_projects:records+=state["model"]["projects"]
    if clock is None:
        # Preserve historical fixture timing exactly.
        return max([1800000000000]+[r["updatedAtMs"] for r in records])+1
    now=clock()
    check(type(now) is int and 1<=now<=MAX,"INVALID_TIME")
    # Never rewind record timestamps when the wall clock moves backward.
    value=max([now]+[r["updatedAtMs"]+1 for r in records])
    check(value<=MAX,"INVALID_TIME")
    return value
