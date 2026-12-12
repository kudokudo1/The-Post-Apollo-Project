"""Disposable history only. No production recovery or permanent deletion API."""
import copy
from TaskHierarchySqliteR3c2 import connect,load,read,validate,check,m10l,MAX_AUTHORITY_REVISION

DDL="CREATE TABLE direct_history (singleton INTEGER PRIMARY KEY CHECK(singleton=1), anchor TEXT NOT NULL, undo_json TEXT NOT NULL, redo_json TEXT NOT NULL, digest TEXT NOT NULL)"
LIMIT=50
MAX_BYTES=16*1024*1024

def history(con,anchor):
    row=con.execute("SELECT * FROM direct_history WHERE singleton=1").fetchone()
    if row is None:return {"anchor":anchor,"undo":[],"redo":[]}
    h={"anchor":row["anchor"],"undo":m10l._unjson(row["undo_json"]),"redo":m10l._unjson(row["redo_json"])}
    check(m10l._hash(h)==row["digest"],"HISTORY_DIGEST_MISMATCH")
    for stack in (h["undo"],h["redo"]):
        check(type(stack) is list and len(stack)<=LIMIT,"INVALID_HISTORY")
        for entry in stack:validate(entry)
    # Any other writer invalidates this history. Never restore across it.
    check(h["anchor"]==anchor,"HISTORY_BASELINE_CHANGED")
    return h

def save(con,h):
    check(len(m10l._canonical_bytes(h))<=MAX_BYTES,"HISTORY_CAPACITY")
    con.execute("INSERT OR REPLACE INTO direct_history VALUES(1,?,?,?,?)",
                (h["anchor"],m10l._json(h["undo"]),m10l._json(h["redo"]),m10l._hash(h)))

def record(con,old,new):
    # Existing transaction owns the connection and commit.
    h=history(con,m10l._hash(old))
    h["undo"]=(h["undo"]+[old])[-LIMIT:]
    h["redo"]=[]
    h["anchor"]=m10l._hash(new)
    save(con,h)

def available(file):
    con=connect(file)
    try:
        con.execute("BEGIN")
        current=load(con)
        h=history(con,current["digest"])
        return {"undo":len(h["undo"]),"redo":len(h["redo"])}
    finally:con.close()

def recover(file,revision,digest,project_id,action,ident=None,stop_at=None):
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        current=load(con);old=current["state"]
        check(type(revision) is int and revision==old["revision"] and digest==current["digest"],"STALE_BASELINE")
        check(revision<MAX_AUTHORITY_REVISION,"REVISION_EXHAUSTED")
        check(not any(o["state"] in m10l.BLOCKED for o in old["model"]["operations"]),"RECOVERY_REVIEW")
        check(any(p["id"]==project_id and p["family"]=="normal" for p in old["model"]["projects"]),"LOCAL_PROJECT_REQUIRED")
        h=history(con,digest)
        nodes=validate(old)
        if action=="remove":
            check(ident in nodes and nodes[ident][0]==project_id,"UNKNOWN_NODE")
            ids={ident}
            while True:
                more={p["id"] for p in old["placements"] if p["parentId"] in ids}
                if more<=ids:break
                ids|=more
            check(not any(o["taskId"] in ids for o in old["model"]["operations"]),"JOURNAL_REFERENCE")
            s=copy.deepcopy(old)
            s["model"]["tasks"]=[t for t in s["model"]["tasks"] if t["id"] not in ids]
            s["buckets"]=[b for b in s["buckets"] if b["id"] not in ids]
            s["origins"]=[o for o in s["origins"] if o["taskId"] not in ids]
            s["placements"]=[p for p in s["placements"] if p["id"] not in ids]
            groups={}
            for p in s["placements"]:groups.setdefault((nodes[p["id"]][0],p["parentId"]),[]).append(p)
            for siblings in groups.values():
                for i,p in enumerate(sorted(siblings,key=lambda p:p["position"])):p["position"]=i
            h["undo"]=(h["undo"]+[old])[-LIMIT:];h["redo"]=[]
        elif action in ("undo","redo"):
            other="redo" if action=="undo" else "undo"
            check(bool(h[action]),"HISTORY_EMPTY")
            s=copy.deepcopy(h[action].pop())
            h[other]=(h[other]+[old])[-LIMIT:]
        else:check(False,"INVALID_ACTION")
        # Never rewind allocation counters or authority revision.
        s["revision"]=revision+1;s["model"]["revision"]=revision+1
        s["nextBucketId"]=max(s["nextBucketId"],old["nextBucketId"])
        for key in ("nextId","nextProjectId","nextOperationId"):
            s["model"][key]=max(s["model"][key],old["model"][key])
        new_nodes=validate(s)
        # Scope guard: history cannot rewrite projects, remote journal, or other projects' records.
        check(s["model"]["projects"]==old["model"]["projects"] and s["model"]["operations"]==old["model"]["operations"],"HISTORY_SCOPE")
        def outside(state,ns):
            return ([t for t in state["model"]["tasks"] if t["projectId"]!=project_id],
                    [b for b in state["buckets"] if b["projectId"]!=project_id],
                    [p for p in state["placements"] if ns[p["id"]][0]!=project_id],
                    [o for o in state["origins"] if ns[o["taskId"]][0]!=project_id])
        check(outside(s,new_nodes)==outside(old,nodes),"HISTORY_SCOPE")
        # Replace only local project records; preserve remote and unrelated record contents.
        # Position offsets avoid transient UNIQUE collisions, including restored records.
        con.execute("DELETE FROM placements WHERE project_id=?",(project_id,))
        con.execute("DELETE FROM origins WHERE task_id IN (SELECT id FROM tasks WHERE project_id=?)",(project_id,))
        con.execute("DELETE FROM tasks WHERE project_id=?",(project_id,))
        con.execute("DELETE FROM buckets WHERE project_id=?",(project_id,))
        con.execute("UPDATE tasks SET position=position+1000")
        con.execute("UPDATE buckets SET position=position+1000")
        for i,t in enumerate(s["model"]["tasks"]):
            if t["projectId"]==project_id:m10l._insert_task(con,t,i)
            else:con.execute("UPDATE tasks SET position=? WHERE id=?",(i,t["id"]))
        for i,b in enumerate(s["buckets"]):
            if b["projectId"]==project_id:
                con.execute("INSERT INTO buckets(id,position,project_id,title,show_progress) VALUES(?,?,?,?,?)",(b["id"],i,b["projectId"],b["title"],int(b.get("showProgress",True))))
            else:con.execute("UPDATE buckets SET position=? WHERE id=?",(i,b["id"]))
        for o in s["origins"]:
            if new_nodes[o["taskId"]][0]==project_id:
                con.execute("INSERT INTO origins VALUES(?,?,?,?)",(o["taskId"],o["noteId"],o["title"],o["occurrence"]))
        for p in s["placements"]:
            if new_nodes[p["id"]][0]==project_id:
                con.execute("INSERT INTO placements VALUES(?,?,?,?)",(p["id"],project_id,p["parentId"],p["position"]))
        model=s["model"]
        con.execute("UPDATE meta SET revision=?,next_id=?,next_project_id=?,next_operation_id=?,model_hash=? WHERE singleton=1",
                    (s["revision"],model["nextId"],model["nextProjectId"],model["nextOperationId"],m10l._hash(model)))
        new_digest=m10l._hash(s)
        con.execute("UPDATE hierarchy_meta SET revision=?,next_bucket_id=?,digest=? WHERE singleton=1",(s["revision"],s["nextBucketId"],new_digest))
        h["anchor"]=new_digest;save(con,h)
        check(load(con)["state"]==s and history(con,new_digest)==h,"PRECOMMIT_READBACK")
        m10l._stop(stop_at,"before_commit");con.commit();m10l._stop(stop_at,"after_commit")
    finally:con.close()
    confirmed=read(file)
    check(confirmed["state"]==s and confirmed["digest"]==new_digest,"POSTCOMMIT_READBACK")
    return confirmed
