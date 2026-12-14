"""R3c.2c synthetic task lifecycle. No live caller or remote dispatch."""
import copy
from .TaskHierarchySqliteR3c2 import connect, load, read, validate, check, m10l, MAX, MAX_AUTHORITY_REVISION

def mutate(file, expected_revision, expected_digest, request, stop_at=None, *, record_history=False):
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        current=load(con);old=current["state"]
        check(type(expected_revision) is int and expected_revision==old["revision"] and expected_digest==current["digest"],"STALE_BASELINE")
        check(not any(o["state"] in m10l.BLOCKED for o in old["model"]["operations"]),"RECOVERY_REVIEW")
        check(type(request) is dict,"INVALID_REQUEST")
        s=copy.deepcopy(old);model=s["model"];nodes=validate(s)
        check(s["revision"]<MAX_AUTHORITY_REVISION,"REVISION_EXHAUSTED")
        tasks={t["id"]:t for t in model["tasks"]}
        projects={p["id"]:p for p in model["projects"]}
        places={p["id"]:p for p in s["placements"]}
        action=request.get("action"); ident=request.get("id")
        now=request.get("nowMs")
        check(type(now) is int and 1<=now<=MAX,"INVALID_TIME")
        def local(pid):
            check(pid is None or pid in projects,"UNKNOWN_PROJECT")
            check(pid is None or projects[pid]["family"]=="normal","REMOTE_PROJECT_REVIEW")
        def siblings(pid,parent,exclude=None):
            return sorted([p for p in places.values() if p["id"]!=exclude and nodes[p["id"]][0]==pid and p["parentId"]==parent],key=lambda p:p["position"])
        def order(items):
            for i,p in enumerate(items):p["position"]=i
        def touch(t):
            check(now>=t["updatedAtMs"] and t["updatedAtMs"]<MAX,"STALE_EDIT_TIME")
            t["updatedAtMs"]=max(now,t["updatedAtMs"]+1)
        if action=="create":
            check(set(request)=={"action","projectId","parentId","position","title","nowMs","confirmFirstChild"},"INVALID_REQUEST")
            pid=request["projectId"];local(pid);parent=request["parentId"]
            if parent is not None:
                check(parent in nodes and nodes[parent][0]==pid,"INVALID_PARENT")
                if nodes[parent][1]=="task" and not siblings(pid,parent):
                    check(request["confirmFirstChild"] is True,"GROUP_CONVERSION_REVIEW")
            check(type(request["confirmFirstChild"]) is bool,"INVALID_REQUEST")
            title=request["title"]
            check(type(title) is str and m10l._validator._text(title,160,True),"INVALID_TITLE")
            check(len(tasks)<200 and model["nextId"]<1000000000,"TASK_CAPACITY")
            dest=siblings(pid,parent);pos=request["position"]
            check(type(pos) is int and 0<=pos<=len(dest),"INVALID_POSITION")
            ident="t"+str(model["nextId"]);model["nextId"]+=1
            t={"id":ident,"title":title,"done":False,"createdAtMs":now,"updatedAtMs":now,
               "priority":"none","description":"","dueDate":None,"projectId":pid,"remote":None,"values":{}}
            model["tasks"].append(t)
            p={"id":ident,"parentId":parent,"position":pos}
            dest.insert(pos,p);order(dest);places[ident]=p
        elif action in ("complete","delete","detachLastSubtask","renameTask","updateDetails"):
            check(ident in tasks,"UNKNOWN_TASK")
            t=tasks[ident];pid=t["projectId"];local(pid);p=places[ident]
            if action=="renameTask":
                check(set(request)=={"action","id","title","nowMs"},"INVALID_REQUEST")
                title=request["title"]
                check(type(title) is str and m10l._validator._text(title,160,True),"INVALID_TITLE")
                check(t["title"]!=title,"NO_CHANGE")
                touch(t);t["title"]=title
            elif action=="updateDetails":
                fields=("priority","description","dueDate")
                check(set(request)=={"action","id","nowMs",*fields},"INVALID_REQUEST")
                for field in fields:
                    check(m10l._validator._task_value(field,request[field]),"INVALID_"+field.upper())
                check(any(t[field]!=request[field] for field in fields),"NO_CHANGE")
                touch(t)
                for field in fields:t[field]=request[field]
            elif action=="complete":
                check(set(request)=={"action","id","done","nowMs"} and type(request["done"]) is bool,"INVALID_REQUEST")
                check(not siblings(pid,ident),"DERIVED_GROUP_COMPLETION")
                check(t["done"]!=request["done"],"NO_CHANGE")
                touch(t);t["done"]=request["done"]
            elif action=="delete":
                check(set(request)=={"action","id","confirmed","nowMs"},"INVALID_REQUEST")
                check(request["confirmed"] is True,"CONFIRM_REQUIRED")
                check(now>=t["updatedAtMs"],"STALE_EDIT_TIME")
                check(not siblings(pid,ident),"CHILDREN_PRESENT")
                parent=p["parentId"]
                if parent is not None and nodes[parent][1]=="task":
                    check(len(siblings(pid,parent))>1,"LAST_CHILD_REVIEW")
                check(not any(o["taskId"]==ident for o in model["operations"]),"JOURNAL_REFERENCE")
                order(siblings(pid,parent,ident));del places[ident]
                model["tasks"].remove(t)
                s["origins"]=[o for o in s["origins"] if o["taskId"]!=ident]
            else:
                check(set(request)=={"action","id","confirmed","parentDone","nowMs"},"INVALID_REQUEST")
                check(request["confirmed"] is True and type(request["parentDone"]) is bool,"CONFIRM_REQUIRED")
                parent=p["parentId"]
                check(parent in tasks and len(siblings(pid,parent))==1,"NOT_LAST_SUBTASK")
                pt=tasks[parent]
                check(now>=pt["updatedAtMs"],"STALE_EDIT_TIME")
                if pt["done"]!=request["parentDone"]:
                    touch(pt);pt["done"]=request["parentDone"]
                pp=places[parent];dest=siblings(pid,pp["parentId"],ident)
                p["parentId"]=pp["parentId"];dest.insert(pp["position"]+1,p);order(dest)
        else:check(False,"INVALID_ACTION")
        s["placements"]=sorted(places.values(),key=lambda p:p["id"])
        s["revision"]+=1;model["revision"]=s["revision"]
        next_nodes=validate(s)
        ot={t["id"]:t for t in old["model"]["tasks"]}
        nt={t["id"]:t for t in model["tasks"]}
        op={p["id"]:p for p in old["placements"]}
        np={p["id"]:p for p in s["placements"]}
        for key in op.keys()-np.keys():con.execute("DELETE FROM placements WHERE id=?",(key,))
        for key in ot.keys()-nt.keys():
            con.execute("DELETE FROM origins WHERE task_id=?",(key,))
            con.execute("DELETE FROM tasks WHERE id=?",(key,))
        for i,t in enumerate(model["tasks"]):
            key=t["id"]
            if key not in ot:m10l._insert_task(con,t,i)
            else:
                con.execute("UPDATE tasks SET position=?,title=?,done=?,updated_ms=?,priority=?,description=?,due_date=? WHERE id=?",(i,t["title"],int(t["done"]),t["updatedAtMs"],t["priority"],t["description"],t["dueDate"],key))
        m10l._stop(stop_at,"after_tasks")
        for key,p in np.items():
            if key not in op:con.execute("INSERT INTO placements VALUES(?,?,?,?)",(key,next_nodes[key][0],p["parentId"],p["position"]))
            elif p!=op[key]:con.execute("UPDATE placements SET parent_id=?,position=? WHERE id=?",(p["parentId"],p["position"],key))
        m10l._stop(stop_at,"after_placements")
        con.execute("UPDATE meta SET revision=?,next_id=?,model_hash=? WHERE singleton=1",(model["revision"],model["nextId"],m10l._hash(model)))
        digest=m10l._hash(s)
        con.execute("UPDATE hierarchy_meta SET revision=?,digest=? WHERE singleton=1",(s["revision"],digest))
        check(load(con)["state"]==s,"PRECOMMIT_READBACK")
        if record_history:
            from .TaskHierarchyHistoryR3i4 import record
            record(con,old,s)
        m10l._stop(stop_at,"before_commit")
        con.commit()
        m10l._stop(stop_at,"after_commit")
    finally:con.close()
    confirmed=read(file)
    check(confirmed["digest"]==digest and confirmed["state"]==s,"POSTCOMMIT_READBACK")
    return confirmed
