"""Test-only hierarchy transaction extension. No production caller."""
import copy
from .TaskHierarchySqliteR3c2 import connect, load, read, validate, check, m10l, MAX, MAX_AUTHORITY_REVISION

def mutate(file, expected_revision, expected_digest, request, stop_at=None, *, record_history=False):
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        current=load(con); old=current["state"]
        check(type(expected_revision) is int and expected_revision==old["revision"] and expected_digest==current["digest"],"STALE_BASELINE")
        check(not any(o["state"] in m10l.BLOCKED for o in old["model"]["operations"]),"RECOVERY_REVIEW")
        check(old["revision"]<MAX_AUTHORITY_REVISION,"REVISION_EXHAUSTED")
        check(type(request) is dict,"INVALID_REQUEST")
        s=copy.deepcopy(old); nodes=validate(s)
        placements={p["id"]:p for p in s["placements"]}
        projects={p["id"]:p for p in s["model"]["projects"]}
        action=request.get("action"); ident=request.get("id")
        def local(pid):
            check(pid is None or pid in projects,"UNKNOWN_PROJECT")
            check(pid is None or projects[pid]["family"]=="normal","REMOTE_PROJECT_REVIEW")
        def siblings(pid,parent,exclude=None):
            return sorted([p for p in placements.values() if p["id"]!=exclude and nodes[p["id"]][0]==pid and p["parentId"]==parent],key=lambda p:p["position"])
        def order(items):
            for i,p in enumerate(items): p["position"]=i
        def insert(items,p,pos):
            check(type(pos) is int and 0<=pos<=len(items),"INVALID_POSITION")
            items.insert(pos,p);order(items)
        def title(value):
            check(type(value) is str and m10l._validator._text(value,160,True),"INVALID_TITLE")
            return value
        if action in ("move","moveDirect"):
            check(set(request)=={"action","id","parentId","position"} and ident in nodes,"INVALID_REQUEST")
            pid,kind=nodes[ident];local(pid)
            target=placements[ident];parent=request["parentId"];previous=target["parentId"]
            check(parent!=ident,"CYCLE")
            if parent is not None:
                check(parent in nodes and nodes[parent][0]==pid,"INVALID_PARENT")
                check(not(kind=="bucket" and nodes[parent][1]=="task"),"BUCKET_UNDER_TASK")
            # Direct UI policy retains the original stored leaf completion bit.
            # While children exist, completion is derived; when the last leaves,
            # the original leaf bit becomes visible again. No extra write.
            if previous!=parent and action=="move":
                if parent is not None and nodes[parent][1]=="task":
                    check(bool(siblings(pid,parent)),"GROUP_CONVERSION_REVIEW")
                if previous is not None and nodes[previous][1]=="task":
                    check(len(siblings(pid,previous))>1,"LAST_CHILD_REVIEW")
            check(previous!=parent or target["position"]!=request["position"],"NO_CHANGE")
            dest=siblings(pid,parent,ident)
            order(siblings(pid,previous,ident))
            target["parentId"]=parent
            insert(dest,target,request["position"])
        elif action=="createBucket":
            check(set(request)=={"action","projectId","parentId","position","title"},"INVALID_REQUEST")
            pid=request["projectId"];local(pid);parent=request["parentId"]
            check(parent is None or (parent in nodes and nodes[parent]==(pid,"bucket")),"INVALID_BUCKET_PARENT")
            check(len(s["buckets"])<200 and s["nextBucketId"]<MAX,"BUCKET_CAPACITY")
            ident="b"+str(s["nextBucketId"]);s["nextBucketId"]+=1
            b={"id":ident,"projectId":pid,"title":title(request["title"])}
            dest=siblings(pid,parent)
            p={"id":ident,"parentId":parent,"position":0}
            insert(dest,p,request["position"])
            s["buckets"].append(b);placements[ident]=p
        elif action=="folderProgress":
            check(set(request)=={"action","id","showProgress"} and type(request["showProgress"]) is bool,"INVALID_REQUEST")
            check(ident in nodes and nodes[ident][1]=="bucket","UNKNOWN_BUCKET")
            local(nodes[ident][0])
            check("show_progress" in {r["name"] for r in con.execute("PRAGMA table_info(buckets)")},"PREFERENCE_SCHEMA_REQUIRED")
            b=next(b for b in s["buckets"] if b["id"]==ident)
            check(b.get("showProgress",True)!=request["showProgress"],"NO_CHANGE")
            if request["showProgress"]:b.pop("showProgress",None)
            else:b["showProgress"]=False
        elif action in ("renameBucket","deleteBucket"):
            check(set(request)==({"action","id","title"} if action=="renameBucket" else {"action","id","confirmed"}),"INVALID_REQUEST")
            check(ident in nodes and nodes[ident][1]=="bucket","UNKNOWN_BUCKET")
            pid=nodes[ident][0];local(pid)
            b=next(b for b in s["buckets"] if b["id"]==ident)
            if action=="renameBucket":
                new=title(request["title"]);check(new!=b["title"],"NO_CHANGE");b["title"]=new
            else:
                check(request["confirmed"] is True,"CONFIRM_REQUIRED")
                check(not siblings(pid,ident),"CHILDREN_PRESENT")
                order(siblings(pid,placements[ident]["parentId"],ident))
                s["buckets"].remove(b);del placements[ident]
        else:
            check(False,"INVALID_ACTION")
        s["placements"]=sorted(placements.values(),key=lambda p:p["id"])
        s["revision"]+=1
        s["model"]["revision"]=s["revision"]
        con.execute("UPDATE meta SET revision=?,model_hash=? WHERE singleton=1",(s["revision"],m10l._hash(s["model"])))
        next_nodes=validate(s)
        old_b={b["id"]:b for b in old["buckets"]}
        new_b={b["id"]:b for b in s["buckets"]}
        old_p={p["id"]:p for p in old["placements"]}
        new_p={p["id"]:p for p in s["placements"]}
        for key in old_p.keys()-new_p.keys():
            con.execute("DELETE FROM placements WHERE id=?",(key,))
        for key in old_b.keys()-new_b.keys():
            con.execute("DELETE FROM buckets WHERE id=?",(key,))
        # Compact bucket catalog positions without transient UNIQUE collisions.
        for i,b in enumerate(s["buckets"]):
            if b["id"] in old_b:
                con.execute("UPDATE buckets SET position=?,title=? WHERE id=?",(i,b["title"],b["id"]))
            else:
                con.execute("INSERT INTO buckets(id,position,project_id,title) VALUES(?,?,?,?)",(b["id"],i,b["projectId"],b["title"]))
        if action=="folderProgress":
            con.execute("UPDATE buckets SET show_progress=? WHERE id=?",(int(request["showProgress"]),ident))
        m10l._stop(stop_at,"after_buckets")
        for key,p in new_p.items():
            if key not in old_p:
                con.execute("INSERT INTO placements VALUES(?,?,?,?)",(key,next_nodes[key][0],p["parentId"],p["position"]))
            elif p!=old_p[key]:
                con.execute("UPDATE placements SET parent_id=?,position=? WHERE id=?",(p["parentId"],p["position"],key))
        m10l._stop(stop_at,"after_placements")
        digest=m10l._hash(s)
        con.execute("UPDATE hierarchy_meta SET revision=?,next_bucket_id=?,digest=? WHERE singleton=1",(s["revision"],s["nextBucketId"],digest))
        check(load(con)["state"]==s,"PRECOMMIT_READBACK")
        if record_history:
            from .TaskHierarchyHistoryR3i4 import record
            record(con,old,s)
        m10l._stop(stop_at,"before_commit")
        con.commit()
        m10l._stop(stop_at,"after_commit")
    finally:
        con.close()
    confirmed=read(file)
    check(confirmed["digest"]==digest and confirmed["state"]==s,"POSTCOMMIT_READBACK")
    return confirmed
