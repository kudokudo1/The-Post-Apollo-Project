"""Disposable project catalog/assignment transaction on the same hierarchy DB."""
import copy
from .TaskHierarchySqliteR3c2 import connect,load,read,validate,check,m10l,MAX,MAX_AUTHORITY_REVISION
from .TaskHierarchyHistoryR3i4 import record

SHAPES={"createProject":{"name"},"renameProject":{"id","name"},
        "deleteProject":{"id","confirmed"},"assignTaskProject":{"taskId","projectId"},
        "transferSubtree":{"id","projectId"},"deleteProjectToProject":{"id","projectId","confirmed"}}

def mutate_project(file,revision,digest,method,args,now,stop_at=None):
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        current=load(con);old=current["state"]
        check(type(revision) is int and revision==old["revision"] and digest==current["digest"],"STALE_BASELINE")
        check(type(method) is str and method in SHAPES and type(args) is dict
              and set(args)==SHAPES[method],"INVALID_REQUEST")
        check(revision<MAX_AUTHORITY_REVISION and type(now) is int and 1<=now<=MAX,"INVALID_TIME_OR_REVISION")
        s=copy.deepcopy(old);model=s["model"];nodes=validate(s)
        check(all(p["family"]=="normal" and not p["fields"] for p in model["projects"])
              and not model["operations"] and all(not t["values"] and t["remote"] is None for t in model["tasks"]),
              "UNREPRESENTABLE_SHARED_MODEL")
        projects={p["id"]:p for p in model["projects"]}
        tasks={t["id"]:t for t in model["tasks"]}
        places={p["id"]:p for p in s["placements"]}
        def touch(row):
            check(now>=row["updatedAtMs"] and row["updatedAtMs"]<MAX,"STALE_EDIT_TIME")
            row["updatedAtMs"]=max(now,row["updatedAtMs"]+1)
        def name(exclude=None):
            value=args["name"]
            check(type(value) is str,"INVALID_PROJECT_NAME")
            value=value.strip()
            check(m10l._validator._text(value,64,True),"INVALID_PROJECT_NAME")
            check(not any(p["id"]!=exclude and p["name"].lower()==value.lower() for p in projects.values()),"DUPLICATE_PROJECT_NAME")
            return value
        def roots(pid,exclude=None):
            return sorted([p for p in places.values() if p["id"]!=exclude and
                           nodes[p["id"]][0]==pid and p["parentId"] is None],key=lambda p:p["position"])
        buckets={b["id"]:b for b in s["buckets"]}
        def children(parent,pid):
            return sorted([p for p in places.values() if nodes[p["id"]][0]==pid
                           and p["parentId"]==parent],key=lambda p:p["position"])
        def subtree(ident):
            ids={ident}
            while True:
                more={p["id"] for p in places.values() if p["parentId"] in ids}
                if more<=ids:return ids
                ids|=more
        def move_tree(ident,pid,position):
            # Only the selected root changes parent; descendants retain order.
            for key in sorted(subtree(ident)):
                if key in tasks:
                    touch(tasks[key]);tasks[key]["projectId"]=pid
                else:buckets[key]["projectId"]=pid
            places[ident]["parentId"]=None
            places[ident]["position"]=position
        if method=="createProject":
            check(len(projects)<30 and model["nextProjectId"]<1000000000,"PROJECT_CAPACITY")
            ident="p"+str(model["nextProjectId"])
            model["nextProjectId"]+=1
            model["projects"].append({"id":ident,"name":name(),"family":"normal","remote":None,
                                      "fields":[],"createdAtMs":now,"updatedAtMs":now})
        elif method=="renameProject":
            ident=args["id"]
            check(type(ident) is str and ident in projects,"UNKNOWN_PROJECT")
            p=projects[ident];value=name(ident)
            check(p["name"]!=value,"NO_CHANGE")
            touch(p);p["name"]=value
        elif method=="assignTaskProject":
            ident=args["taskId"];pid=args["projectId"]
            check(type(ident) is str and ident in tasks,"UNKNOWN_TASK")
            check(pid is None or (type(pid) is str and pid in projects),"UNKNOWN_PROJECT")
            t=tasks[ident];previous=t["projectId"]
            check(previous!=pid,"NO_CHANGE")
            # The legacy single-task assignment cannot silently move a subtree
            # or detach a child from its folder. Require a future explicit route.
            check(places[ident]["parentId"] is None and not any(p["parentId"]==ident for p in places.values()),"HIERARCHY_TRANSFER_REVIEW")
            dest=roots(pid);source=roots(previous,ident)
            for i,p in enumerate(source):p["position"]=i
            places[ident]["position"]=len(dest)
            touch(t);t["projectId"]=pid
        elif method=="transferSubtree":
            ident=args["id"];pid=args["projectId"]
            check(type(ident) is str and ident in nodes,"UNKNOWN_NODE")
            check(type(pid) is str and pid in projects,"UNKNOWN_PROJECT")
            previous=nodes[ident][0]
            check(previous!=pid,"NO_CHANGE")
            parent=places[ident]["parentId"]
            siblings=children(parent,previous)
            # A task with its last child removed changes completion semantics.
            # Keep this explicit review boundary instead of guessing.
            check(parent not in tasks or len(siblings)>1,"LAST_CHILD_REVIEW")
            dest=len(roots(pid))
            for i,p in enumerate(p for p in siblings if p["id"]!=ident):p["position"]=i
            move_tree(ident,pid,dest)
        elif method=="deleteProjectToProject":
            ident=args["id"];pid=args["projectId"]
            check(type(ident) is str and ident in projects and type(pid) is str
                  and pid in projects,"UNKNOWN_PROJECT")
            check(ident!=pid,"NO_CHANGE")
            check(args["confirmed"] is True,"CONFIRM_REQUIRED")
            check(now>=projects[ident]["updatedAtMs"],"STALE_EDIT_TIME")
            for i,p in enumerate(roots(ident),len(roots(pid))):
                move_tree(p["id"],pid,i)
            model["projects"].remove(projects[ident])
        else:
            ident=args["id"]
            check(type(ident) is str and ident in projects,"UNKNOWN_PROJECT")
            check(args["confirmed"] is True,"CONFIRM_REQUIRED")
            check(now>=projects[ident]["updatedAtMs"],"STALE_EDIT_TIME")
            # Preserve the legacy delete-project contract for flat projects.
            # Hierarchical deletion needs explicit folder disposition, not a
            # silent flatten or an inaccessible unassigned folder tree.
            check(not any(b["projectId"]==ident for b in s["buckets"])
                  and not any(nodes[p["id"]][0]==ident and p["parentId"] is not None for p in places.values()),
                  "HIERARCHY_DELETE_REVIEW")
            dest=roots(None)
            for i,p in enumerate(roots(ident),len(dest)):
                t=tasks[p["id"]];touch(t);t["projectId"]=None;p["position"]=i
            model["projects"].remove(projects[ident])
        s["revision"]+=1;model["revision"]=s["revision"]
        new_nodes=validate(s)
        # Retain IDs and all unrelated task columns, origins and history.
        old_projects={p["id"]:p for p in old["model"]["projects"]}
        new_projects={p["id"]:p for p in model["projects"]}
        for i,p in enumerate(model["projects"]):
            if p["id"] not in old_projects:m10l._insert_project(con,p,i)
            elif p!=old_projects[p["id"]]:
                con.execute("UPDATE projects SET name=?,updated_ms=? WHERE id=?",(p["name"],p["updatedAtMs"],p["id"]))
        m10l._stop(stop_at,"after_projects")
        old_tasks={t["id"]:t for t in old["model"]["tasks"]}
        old_places={p["id"]:p for p in old["placements"]}
        for t in model["tasks"]:
            if t!=old_tasks[t["id"]]:
                con.execute("UPDATE tasks SET project_id=?,updated_ms=? WHERE id=?",(t["projectId"],t["updatedAtMs"],t["id"]))
        old_buckets={b["id"]:b for b in old["buckets"]}
        for b in s["buckets"]:
            if b!=old_buckets[b["id"]]:
                con.execute("UPDATE buckets SET project_id=? WHERE id=?",(b["projectId"],b["id"]))
        for p in s["placements"]:
            ident=p["id"]
            if p!=old_places[ident] or nodes[ident]!=new_nodes[ident]:
                con.execute("UPDATE placements SET project_id=?,parent_id=?,position=? WHERE id=?",(new_nodes[ident][0],p["parentId"],p["position"],ident))
        m10l._stop(stop_at,"after_assignments")
        for ident in old_projects.keys()-new_projects.keys():
            con.execute("DELETE FROM projects WHERE id=?",(ident,))
        # Compact surviving catalog positions in ascending order.
        for i,p in enumerate(model["projects"]):
            con.execute("UPDATE projects SET position=? WHERE id=?",(i,p["id"]))
        con.execute("UPDATE meta SET revision=?,next_project_id=?,model_hash=? WHERE singleton=1",
                    (model["revision"],model["nextProjectId"],m10l._hash(model)))
        new_digest=m10l._hash(s)
        con.execute("UPDATE hierarchy_meta SET revision=?,digest=? WHERE singleton=1",(s["revision"],new_digest))
        check(load(con)["state"]==s,"PRECOMMIT_READBACK")
        record(con,old,s)
        m10l._stop(stop_at,"before_commit")
        con.commit()
        m10l._stop(stop_at,"after_commit")
    finally:con.close()
    confirmed=read(file)
    check(confirmed["state"]==s and confirmed["digest"]==new_digest,"POSTCOMMIT_READBACK")
    return confirmed
