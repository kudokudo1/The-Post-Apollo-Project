"""Dedicated TASKS process candidate; real-source entry deliberately disabled."""
from datetime import date
import json
import os
from pathlib import Path
import sys

# Python -I intentionally does not include the script directory.
sys.path.insert(0,str(Path(__file__).resolve().parent))
from task_records.TaskHierarchySqliteR3c2 import check
from task_records.owned_session import OwnedSession
from task_records.transport import packet,serve,unique

PRODUCTION_ENABLED=False

def main():
    # No environment variable, argv or fixture review can enable production.
    # Refuse before touching a path unless this is the dedicated CI rehearsal.
    check(len(sys.argv)==4 and sys.argv[1]=="--rehearse"
          and os.environ.get("GITHUB_ACTIONS")=="true"
          and os.environ.get("POST_APOLLO_R3P3B_DISPOSABLE_CI")=="1","PRODUCTION_DISABLED")
    root=Path(sys.argv[2])
    review=json.loads(sys.argv[3],object_pairs_hook=unique)
    with OwnedSession(root,review) as owned:
        day=date.today().isoformat()
        before=owned.baseline(owned.last["revision"],owned.last["digest"])
        initial=packet(before["result"],owned.file,day)
        owned.baseline(owned.last["revision"],owned.last["digest"])
        serve(owned,initial,day)

if __name__=="__main__":
    try:main()
    except Exception:sys.exit(1)
