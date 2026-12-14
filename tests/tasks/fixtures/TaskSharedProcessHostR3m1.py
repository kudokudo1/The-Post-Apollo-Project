"""Synthetic shared writer process. Explicit CI-only fixture; no live path."""
import json
import os
from pathlib import Path
import secrets
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
sys.path.insert(0,str(Path(__file__).resolve().parent))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskHierarchySqliteR3c2 import read,check
from TaskProjectProcessHostR3k import unique
from test_task_shared_projection_r3l1 import project

LIMIT=1048576
def emit(reply):
    raw=json.dumps(reply,ensure_ascii=True,allow_nan=False,separators=(",",":"))
    check(len(raw)<=2*LIMIT,"RESPONSE_LIMIT")
    print(raw,flush=True)

def packet(result):
    view=project(result)
    return {k:view[k] for k in ("revision","digest","snapshot")}

def main():
    check(os.environ.get("GITHUB_ACTIONS")=="true" and
          os.environ.get("POST_APOLLO_R3M1_DISPOSABLE_CI")=="1","FIXTURE_ONLY")
    check(len(sys.argv)==2,"EXPLICIT_FIXTURE_REQUIRED")
    file=Path(sys.argv[1])
    adapter=SharedAdmission(file)
    session=secrets.token_hex(24)
    emit({"protocol":1,"session":session,"id":0,"ok":True,"packet":packet(read(file))})
    expected=1
    while True:
        raw=sys.stdin.buffer.readline(LIMIT+1)
        if not raw:return
        check(len(raw)<=LIMIT and raw.endswith(b"\n"),"REQUEST_LIMIT")
        q=json.loads(raw,object_pairs_hook=unique)
        check(type(q) is dict and q.get("protocol")==1 and q.get("session")==session
              and type(q.get("id")) is int and q["id"]==expected,"SESSION_OR_SEQUENCE")
        expected+=1
        reply={"protocol":1,"session":session,"id":q["id"]}
        try:
            check(set(q)=={"protocol","session","id","surface","method","revision","digest","args"},"INVALID_REQUEST")
            # This first native increment admits only the already merged routes.
            check(q["surface"] in ("HUB","PROJECTS","PLANNER","DETAILS"),"UNSUPPORTED_ROUTE")
            result=adapter.submit(q["surface"],q["method"],q["revision"],q["digest"],q["args"])
            observed=read(file)
            check(result==observed,"READBACK_CHANGED")
            check(observed["state"]["revision"]==q["revision"]+1,"REVISION_MISMATCH")
            reply.update(ok=True,packet=packet(observed))
        except Exception:
            # No retry or implied rollback: commit outcome may be uncertain.
            emit({**reply,"ok":False,"error":"WRITE_NOT_CONFIRMED"})
            return
        emit(reply)

if __name__=="__main__":
    try:main()
    except Exception:sys.exit(1)
