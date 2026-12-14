"""Synthetic shared writer process. Explicit CI-only fixture; no live path."""
import json
import os
from pathlib import Path
import secrets
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
sys.path.insert(0,str(Path(__file__).resolve().parent))
from TaskSharedAdmissionR3l3 import SharedAdmission
from TaskHierarchySqliteR3c2 import read,check,m10l
from TaskHierarchyBackupR3n1 import observe
from TaskInterruptedWriteReviewR3m4a import identity,review,valid
from TaskProjectProcessHostR3k import unique,snapshot
from TaskProjectDirectHostR3i import DirectHost
from test_task_shared_projection_r3l1 import project

LIMIT=1048576
def emit(reply):
    raw=json.dumps(reply,ensure_ascii=True,allow_nan=False,separators=(",",":"))
    check(len(raw)<=2*LIMIT,"RESPONSE_LIMIT")
    print(raw,flush=True)

def packet(result,file):
    view=project(result)
    p={k:view[k] for k in ("revision","digest","snapshot")}
    # Every local project has its own scoped receipt, at the same authority
    # revision. An absent project never falls back to p1 or another project.
    p["folders"]={}
    for project_row in result["state"]["model"]["projects"]:
        ident=project_row["id"]
        folder=snapshot(DirectHost(file,ident))
        check(folder["revision"]==p["revision"] and folder["digest"]==p["digest"],"FOLDER_READBACK_CHANGED")
        p["folders"][ident]={**folder,"projectId":ident}
    observation=observe(file)
    check(observation["result"]==result,"READBACK_CHANGED")
    p["historyDigest"]=observation["historyDigest"]
    return p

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
    initial=packet(read(file),file)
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
    session=secrets.token_hex(24)
    emit({"protocol":1,"session":session,"id":0,"ok":True,"packet":initial})
    expected=1
    reviewed=None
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
            surface=q["surface"]
            check(surface in ("HUB","PROJECTS","PLANNER","DETAILS","NOTES","FOLDER","RECOVERY_REVIEW","RECOVERY"),"UNSUPPORTED_ROUTE")
            if surface=="RECOVERY_REVIEW":
                check(q["args"]=={},"INVALID_REVIEW_REQUEST")
                before=read(file)
                reviewed=adapter.recovery_preview(q["revision"],q["digest"],q["method"])
                check(read(file)==before,"REVIEW_CHANGED_SOURCE")
                emit({**reply,"ok":True,"review":reviewed,"packet":packet(before,file)})
                continue
            if surface=="RECOVERY":
                check(reviewed is not None and reviewed["method"]==q["method"]
                      and reviewed["revision"]==q["revision"] and reviewed["digest"]==q["digest"]
                      and q["args"]=={"confirmed":True,"targetDigest":reviewed["targetDigest"]},
                      "EXACT_REVIEW_REQUIRED")
            # A write attempt consumes the review, even when unconfirmed.
            reviewed=None
            if surface=="FOLDER":
                check(q["method"]=="edit" and type(q["args"]) is dict
                      and set(q["args"])=={"projectId","command"}
                      and type(q["args"]["projectId"]) is str,"INVALID_REQUEST")
                result=adapter.project_edit(q["args"]["projectId"],q["revision"],q["digest"],q["args"]["command"])
                observed=read(file)
                check(result["revision"]==observed["state"]["revision"]
                      and result["digest"]==observed["digest"],"READBACK_CHANGED")
            else:
                result=adapter.submit(surface,q["method"],q["revision"],q["digest"],q["args"])
                observed=read(file)
                if surface=="NOTES":
                    check(result["result"]==observed,"READBACK_CHANGED")
                    reply["imported"]={"added":result["added"],"skipped":result["skipped"]}
                else:check(result==observed,"READBACK_CHANGED")
            check(observed["state"]["revision"]==q["revision"]+1,"REVISION_MISMATCH")
            reply.update(ok=True,packet=packet(observed,file))
        except Exception:
            # No retry or implied rollback: commit outcome may be uncertain.
            emit({**reply,"ok":False,"error":"WRITE_NOT_CONFIRMED"})
            return
        emit(reply)

if __name__=="__main__":
    try:main()
    except Exception:sys.exit(1)
