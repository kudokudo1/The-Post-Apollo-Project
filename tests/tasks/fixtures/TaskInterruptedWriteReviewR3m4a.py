"""Fixture-only independent interrupted-write inspection.

Observation is not acknowledgment, attribution, replay permission or a
production recovery service. No writes are made by this inspector.
"""
from pathlib import Path
from TaskHierarchyBackupR3n1 import guard,observe
from TaskHierarchySqliteR3c2 import check,m10l

def identity(observation):
    r=observation["result"]
    return {"revision":r["state"]["revision"],"digest":r["digest"],
            "historyDigest":observation["historyDigest"]}

def valid(value):
    return (type(value) is dict and set(value)=={"revision","digest","historyDigest"}
            and type(value["revision"]) is int and value["revision"]>=0
            and all(type(value[k]) is str and len(value[k])==64
                    and all(c in "0123456789abcdef" for c in value[k])
                    for k in ("digest","historyDigest")))

def review(file,baseline,expected=None):
    def report(status,observed=None):
        return {"status":status,"observed":observed,"writeReady":False,
                "savedAcknowledged":False,"clearDraft":False,
                "replayAuthorized":False,"attributionProven":False,
                "manualReviewRequired":True}
    try:
        check(isinstance(file,Path) and file.name=="hierarchy-r3c2.db","FIXTURE_ONLY")
        guard(file.parent)
        check(valid(baseline),"INVALID_BASELINE")
        check(expected is None or (valid(expected) and expected["revision"]==baseline["revision"]+1
              and expected["digest"]!=baseline["digest"]),"INVALID_EXPECTED")
    except Exception:return report("INVALID_REVIEW_INPUT")
    try:
        current=observe(file);actual=identity(current)
    except Exception:return report("UNVERIFIED_DATABASE")
    if actual==baseline:return report("BASELINE_OBSERVED",actual)
    if expected is not None and actual==expected:
        return report("EXPECTED_STATE_OBSERVED_UNACKNOWLEDGED",actual)
    if actual["revision"]==baseline["revision"]+1 and current["history"]["undo"]:
        previous=current["history"]["undo"][-1]
        if previous["revision"]==baseline["revision"] and m10l._hash(previous)==baseline["digest"]:
            return report("SUCCESSOR_OBSERVED_UNATTRIBUTED",actual)
    return report("DIVERGED_OR_UNVERIFIED_SUCCESSOR",actual)
