"""Synthetic shared writer process. Explicit CI-only fixture; no live path."""
import json
import os
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
sys.path.insert(0,str(Path(__file__).resolve().parent))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskHierarchySqliteR3c2 import read,check,m10l
from TaskInterruptedWriteReviewR3m4a import identity,review,valid
from task_records.transport import emit,packet,serve,unique

FIXTURE_DAY="2026-12-12"

def main():
    check(os.environ.get("GITHUB_ACTIONS")=="true" and
          os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1","FIXTURE_ONLY")
    check(len(sys.argv) in (2,4),"EXPLICIT_FIXTURE_REQUIRED")
    file=Path(sys.argv[1])
    adapter=SharedAdmission(file)
    mode=sys.argv[2] if len(sys.argv)==4 else "fresh"
    if mode=="inspect":
        baseline=json.loads(sys.argv[3],object_pairs_hook=unique)
        check(valid(baseline),"INVALID_BASELINE")
        emit(review(file,baseline))
        return
    initial=packet(read(file),file,FIXTURE_DAY)
    if mode=="resume":
        approved=json.loads(sys.argv[3],object_pairs_hook=unique)
        check(valid(approved) and approved=={k:initial[k] for k in ("revision","digest","historyDigest")},
              "READMISSION_BASELINE_CHANGED")
    elif mode=="fault":
        check(os.environ.get("POST_APOLLO_R3M4C_FAULT_CI")=="1"
              and sys.argv[3] in ("before_commit","after_commit"),"FAULT_FIXTURE_ONLY")
        phase=sys.argv[3]
        original_stop=m10l._stop
        def stop(selected,at):
            if at==phase:os._exit(73)
            return original_stop(selected,at)
        m10l._stop=stop
    else:check(mode=="fresh","INVALID_MODE")
    serve(adapter,initial,FIXTURE_DAY)

if __name__=="__main__":
    try:main()
    except Exception:sys.exit(1)
