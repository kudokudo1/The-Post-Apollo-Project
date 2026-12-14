"""Explicit export-to-candidate tool. No live task path, installation or activation."""
import json
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent))
from task_records.custody import LIMIT
from task_records.migration import stage_export,verify_candidate
from task_records.TaskHierarchySqliteR3c2 import check

def main():
    check(len(sys.argv)==4 and sys.argv[1] in ("--stage-export","--verify-candidate"),"EXPLICIT_ACTION_REQUIRED")
    root=Path(sys.argv[2])
    if sys.argv[1]=="--stage-export":
        raw=sys.stdin.buffer.read(LIMIT+1)
        check(len(raw)<=LIMIT,"SOURCE_LIMIT")
        info=stage_export(root,raw,sys.argv[3])
    else:
        info=verify_candidate(root,sys.argv[3])
    print(json.dumps(info,sort_keys=True),flush=True)

if __name__=="__main__":
    try:main()
    except Exception:
        # Do not echo source data, paths or exceptions to stdout/stderr.
        print("TASKS_OFFLINE_CANDIDATE_REFUSED",file=sys.stderr)
        sys.exit(1)
