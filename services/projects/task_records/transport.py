"""Shared bounded request/response transport, not a production launch endpoint.

The caller owns authorization, exclusive ownership, process lifetime and
the database path. This module does not open a default data path, start
on import, or confer authority from a session nonce. The current caller
remains the disposable CI host; no production entrypoint exists.
"""
import json
import secrets
import sys
from .TaskHierarchySqliteR3c2 import read,check
from .TaskProjectDirectHostR3i import scoped_snapshots
from .projection import project
from .observation import observe

def unique(pairs):
    result={}
    for k,v in pairs:
        check(k not in result,"DUPLICATE_KEY")
        result[k]=v
    return result

def snapshot(host):
    first=host.snapshot()
    first.update(host.history_status())
    check(host.snapshot()["digest"]==first["digest"],"SNAPSHOT_CHANGED")
    return first

LIMIT=1048576
def emit(reply):
    raw=json.dumps(reply,ensure_ascii=True,allow_nan=False,separators=(",",":"))
    check(len(raw)<=2*LIMIT,"RESPONSE_LIMIT")
    print(raw,flush=True)

def packet(result,file,day):
    view=project(result,day)
    p={k:view[k] for k in ("revision","digest","snapshot")}
    # Independently observe the committed state, its validated global
    # history and SQLite integrity in ONE read transaction. Reconstruct all
    # read-only project receipts from that exact snapshot rather than opening
    # and validating the same entire database three times per project.
    observation=observe(file)
    check(observation["result"]==result,"READBACK_CHANGED")
    ids=[row["id"] for row in result["state"]["model"]["projects"]]
    scoped=scoped_snapshots(observation["result"],ids)
    counts={k:len(observation["history"][k]) for k in ("undo","redo")}
    p["folders"]={}
    for ident in ids:
        folder=scoped[ident]
        check(folder["revision"]==p["revision"] and folder["digest"]==p["digest"],"FOLDER_READBACK_CHANGED")
        p["folders"][ident]={**folder,**counts,"projectId":ident}
    p["historyDigest"]=observation["historyDigest"]
    return p

def serve(adapter,initial,day):
    """Run the existing request loop on a caller-supplied adapter.
    
    Any unconfirmed mutation closes the session without retry. Read-only
    review never advances revision; every write uses the adapter's
    existing transaction admission and exact revision/digest checks.
    """
    file=adapter.file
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
                emit({**reply,"ok":True,"review":reviewed,"packet":packet(before,file,day)})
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
            reply.update(ok=True,packet=packet(observed,file,day))
        except Exception:
            # No retry or implied rollback: commit outcome may be uncertain.
            emit({**reply,"ok":False,"error":"WRITE_NOT_CONFIRMED"})
            return
        emit(reply)

