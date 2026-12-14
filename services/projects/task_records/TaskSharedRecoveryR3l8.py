"""Explicit global history rehearsal, never a production recovery entry."""
import copy
from pathlib import Path
from .TaskHierarchySqliteR3c2 import connect,load,read,validate,check,m10l,MAX_AUTHORITY_REVISION
from .TaskHierarchyHistoryR3i4 import history,save,LIMIT

METHODS={"undoShared":"undo","redoShared":"redo"}

def guard(file):
    check(isinstance(file,Path) and file.is_absolute()
          and file.parent.name.startswith("tasks-r3l3-")
          and file.parent.resolve()==file.parent,"FIXTURE_ONLY")
    check((file.parent/"R3L3_TEST_ONLY").read_bytes()==b"R3L3_SYNTHETIC_ONLY\n","FIXTURE_ONLY")

def local(s):
    validate(s)
    model=s["model"]
    check(all(p["family"]=="normal" and not p["fields"] for p in model["projects"])
          and not model["operations"] and all(not t["values"] and t["remote"] is None for t in model["tasks"]),
          "UNREPRESENTABLE_SHARED_MODEL")

def inspect(con,revision,digest,method):
    current=load(con);old=current["state"]
    check(type(revision) is int and revision==old["revision"] and digest==current["digest"],"STALE_BASELINE")
    check(type(method) is str and method in METHODS,"INVALID_RECOVERY_METHOD")
    check(revision<MAX_AUTHORITY_REVISION,"REVISION_EXHAUSTED")
    local(old)
    h=history(con,digest);action=METHODS[method]
    check(bool(h[action]),"HISTORY_EMPTY")
    target=h[action][-1]
    local(target)
    return old,h,action,target

def review_changes(old,target):
    """Describe actual record changes, including same-count edits and moves."""
    collections=(("project","id",old["model"]["projects"],target["model"]["projects"]),
                 ("task","id",old["model"]["tasks"],target["model"]["tasks"]),
                 ("folder","id",old["buckets"],target["buckets"]),
                 ("placement","id",old["placements"],target["placements"]),
                 ("origin","taskId",old["origins"],target["origins"]))
    rows=[]
    for kind,key,left,right in collections:
        before={r[key]:r for r in left};after={r[key]:r for r in right}
        for ident in sorted(before.keys()|after.keys()):
            a=before.get(ident);b=after.get(ident)
            if a==b:continue
            fields=sorted(k for k in a.keys()|b.keys() if a.get(k)!=b.get(k)) if a is not None and b is not None else []
            rows.append({"kind":kind,"id":ident,"action":"add" if a is None else "remove" if b is None else "change",
                         "fields":fields,"beforeLabel":(a or {}).get("name",(a or {}).get("title","")),
                         "afterLabel":(b or {}).get("name",(b or {}).get("title",""))})
    return rows

def preview(file,revision,digest,method):
    guard(file)
    return _preview(file,revision,digest,method)

def _preview(file,revision,digest,method):
    con=connect(file)
    try:
        con.execute("BEGIN")
        old,h,action,target=inspect(con,revision,digest,method)
        def counts(s):
            return {"projects":len(s["model"]["projects"]),"tasks":len(s["model"]["tasks"]),
                    "folders":len(s["buckets"]),"origins":len(s["origins"])}
        return {"scope":"ALL_LOCAL_TASKS","revision":revision,"digest":digest,
                "targetDigest":m10l._hash(target),"method":method,
                "before":counts(old),"after":counts(target),"changes":review_changes(old,target),"writeReady":False}
    finally:con.close()

def recover_shared(file,revision,digest,method,target_digest,confirmed,stop_at=None):
    guard(file)
    return _recover_shared(file,revision,digest,method,target_digest,confirmed,stop_at)

def _recover_shared(file,revision,digest,method,target_digest,confirmed,stop_at=None):
    check(confirmed is True,"CONFIRM_REQUIRED")
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        old,h,action,target=inspect(con,revision,digest,method)
        check(type(target_digest) is str and target_digest==m10l._hash(target),"RECOVERY_TARGET_CHANGED")
        s=copy.deepcopy(h[action].pop())
        other="redo" if action=="undo" else "undo"
        h[other]=(h[other]+[old])[-LIMIT:]
        # Restore contents, never rewind any allocated identity or authority revision.
        s["revision"]=revision+1;s["model"]["revision"]=revision+1
        s["nextBucketId"]=max(s["nextBucketId"],old["nextBucketId"])
        model=s["model"]
        for key in ("nextId","nextProjectId","nextOperationId"):
            model[key]=max(model[key],old["model"][key])
        nodes=validate(s)
        # All records are local and validated; no remote intent is ever erased.
        # The existing foreign-key constraints remain active throughout.
        for table in ("placements","origins","tasks","buckets","projects"):
            con.execute("DELETE FROM "+table)
        m10l._stop(stop_at,"after_clear")
        for i,p in enumerate(model["projects"]):m10l._insert_project(con,p,i)
        for i,t in enumerate(model["tasks"]):m10l._insert_task(con,t,i)
        for i,b in enumerate(s["buckets"]):
            con.execute("INSERT INTO buckets(id,position,project_id,title,show_progress) VALUES(?,?,?,?,?)",
                        (b["id"],i,b["projectId"],b["title"],int(b.get("showProgress",True))))
        for o in s["origins"]:
            con.execute("INSERT INTO origins VALUES(?,?,?,?)",(o["taskId"],o["noteId"],o["title"],o["occurrence"]))
        for p in s["placements"]:
            con.execute("INSERT INTO placements VALUES(?,?,?,?)",(p["id"],nodes[p["id"]][0],p["parentId"],p["position"]))
        con.execute("UPDATE meta SET revision=?,next_id=?,next_project_id=?,next_operation_id=?,model_hash=? WHERE singleton=1",
                    (s["revision"],model["nextId"],model["nextProjectId"],model["nextOperationId"],m10l._hash(model)))
        new_digest=m10l._hash(s)
        con.execute("UPDATE hierarchy_meta SET revision=?,next_bucket_id=?,digest=? WHERE singleton=1",
                    (s["revision"],s["nextBucketId"],new_digest))
        h["anchor"]=new_digest;save(con,h)
        check(load(con)["state"]==s and history(con,new_digest)==h,"PRECOMMIT_READBACK")
        m10l._stop(stop_at,"before_commit")
        con.commit()
        m10l._stop(stop_at,"after_commit")
    finally:con.close()
    confirmed_result=read(file)
    check(confirmed_result["state"]==s and confirmed_result["digest"]==new_digest,"POSTCOMMIT_READBACK")
    return confirmed_result
