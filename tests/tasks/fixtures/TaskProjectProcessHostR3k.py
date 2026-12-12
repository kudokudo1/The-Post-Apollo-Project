"""Explicit synthetic-only Quickshell transport. No production path or activation."""
import json
import os
from pathlib import Path
import secrets
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
from TaskProjectDirectHostR3i import DirectHost
from TaskHierarchySqliteR3c2 import check,read

LIMIT=65536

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

def emit(message):
    raw=json.dumps(message,ensure_ascii=True,allow_nan=False,separators=(",",":"))
    check(len(raw)<=LIMIT,"RESPONSE_LIMIT")
    print(raw,flush=True)

def main():
    check(os.environ.get("POST_APOLLO_R3K_DISPOSABLE_CI")=="1","FIXTURE_ONLY")
    check(len(sys.argv)==2,"EXPLICIT_FIXTURE_REQUIRED")
    file=Path(sys.argv[1])
    check(file.is_absolute() and file.parent.name.startswith("tasks-r3k-") and file.parent.resolve()==file.parent,"FIXTURE_ONLY")
    check((file.parent/"R3K_TEST_ONLY").is_file() and (file.parent/"R3K_TEST_ONLY").read_bytes()==b"R3K_SYNTHETIC_ONLY\n","FIXTURE_ONLY")
    host=DirectHost(file,"p1")
    # Verify before advertising a session. Existing path checks remain authoritative.
    initial=snapshot(host)
    session=secrets.token_hex(24)
    emit({"protocol":1,"session":session,"id":0,"ok":True,"snapshot":initial})
    expected=1
    while True:
        raw=sys.stdin.buffer.readline(LIMIT+1)
        if not raw:return
        check(len(raw)<=LIMIT and raw.endswith(b"\n"),"REQUEST_LIMIT")
        q=json.loads(raw,object_pairs_hook=unique)
        check(type(q) is dict and q.get("protocol")==1 and q.get("session")==session and type(q.get("id")) is int and q["id"]==expected,"SESSION_OR_SEQUENCE")
        expected+=1
        reply={"protocol":1,"session":session,"id":q["id"]}
        try:
            if q.get("kind")=="snapshot":
                check(set(q)=={"protocol","session","id","kind"},"INVALID_REQUEST")
            elif q.get("kind")=="edit":
                check(set(q)=={"protocol","session","id","kind","revision","digest","command"},"INVALID_REQUEST")
                result=host.execute(q["revision"],q["digest"],q["command"])
                check(snapshot(host)["digest"]==result["digest"],"READBACK_CHANGED")
            else:check(False,"INVALID_REQUEST")
            reply.update(ok=True,snapshot=snapshot(host))
        except Exception:
            # Do not echo arbitrary exception text, data, or paths.
            reply.update(ok=False,error="EDIT_NOT_CONFIRMED")
            try:reply["snapshot"]=snapshot(host)
            except Exception:pass
        emit(reply)

if __name__=="__main__":
    try:main()
    except Exception:
        sys.exit(1)
