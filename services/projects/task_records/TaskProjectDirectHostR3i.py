"""Test-only direct command adapter; owns no production path or registry."""
import copy
from .clock import mutation_time
from .TaskHierarchyHistoryR3i4 import recover, available
from .TaskHierarchySqliteR3c2 import read, validate, check
from .TaskHierarchyTransactionsR3c2b import mutate as bucket
from .TaskLifecycleSqliteR3c2c import mutate as task

class DirectHost:
    def __init__(self,file,project_id,*,clock=None):
        self.file=file
        self.project_id=project_id
        self.clock=clock

    def history_status(self):
        return available(self.file)

    def snapshot(self):
        result=read(self.file);s=result["state"];nodes=validate(s)
        project=next((p for p in s["model"]["projects"] if p["id"]==self.project_id),None)
        check(project is not None and project["family"]=="normal","LOCAL_PROJECT_REQUIRED")
        records={t["id"]:t for t in s["model"]["tasks"]}
        records.update({b["id"]:b for b in s["buckets"]})
        groups={}
        for p in s["placements"]:
            if nodes[p["id"]][0]==self.project_id:
                groups.setdefault(p["parentId"],[]).append(p)
        rows=[]
        def visit(parent):
            for p in sorted(groups.get(parent,[]),key=lambda x:x["position"]):
                ident=p["id"];kind=nodes[ident][1]
                rows.append({"id":ident,"kind":"folder" if kind=="bucket" else "task",
                             "title":records[ident]["title"],"parent":parent,
                             "done":records[ident].get("done",False),
                             "showProgress":kind=="bucket" and records[ident].get("showProgress",True)})
                visit(ident)
        visit(None)
        return {"revision":s["revision"],"digest":result["digest"],
                "state":{"nextId":max(s["nextBucketId"],s["model"]["nextId"]),"nodes":rows},
                "writeReady":False}

    def execute(self,revision,digest,command):
        snap=self.snapshot()
        check(type(revision) is int and revision==snap["revision"] and digest==snap["digest"],"STALE_BASELINE")
        check(type(command) is dict,"INVALID_COMMAND")
        action=command.get("action")
        nodes={n["id"]:n for n in snap["state"]["nodes"]}
        ident=command.get("id")
        def children(parent,exclude=None):
            return [n for n in nodes.values() if n["parent"]==parent and n["id"]!=exclude]
        def parent_ok(parent):
            check(parent is None or parent in nodes,"INVALID_PARENT")
        raw=read(self.file)["state"]
        now=mutation_time(raw,self.clock,include_projects=False)
        if action in ("undo","redo","remove"):
            check(set(command)==({"action","id"} if action=="remove" else {"action"}),"INVALID_COMMAND")
            result=recover(self.file,revision,digest,self.project_id,action,ident)
        elif action=="create":
            check(set(command)=={"action","kind","parent","title"},"INVALID_COMMAND")
            kind=command["kind"];parent=command["parent"];parent_ok(parent)
            check(kind in ("folder","task"),"INVALID_KIND")
            q={"action":"createBucket" if kind=="folder" else "create",
               "projectId":self.project_id,"parentId":parent,
               "position":len(children(parent)),"title":command["title"]}
            if kind=="task":
                q.update(nowMs=now,confirmFirstChild=True)
                result=task(self.file,revision,digest,q,record_history=True)
            else:result=bucket(self.file,revision,digest,q,record_history=True)
        elif action in ("rename","done"):
            check(ident in nodes,"UNKNOWN_NODE")
            n=nodes[ident]
            if action=="rename":
                check(set(command)=={"action","id","title"},"INVALID_COMMAND")
                q={"action":"renameBucket" if n["kind"]=="folder" else "renameTask",
                   "id":ident,"title":command["title"]}
                if n["kind"]=="folder":result=bucket(self.file,revision,digest,q,record_history=True)
                else:
                    q["nowMs"]=now;result=task(self.file,revision,digest,q,record_history=True)
            else:
                check(set(command)=={"action","id"} and n["kind"]=="task","INVALID_COMMAND")
                result=task(self.file,revision,digest,{"action":"complete","id":ident,
                            "done":not n["done"],"nowMs":now},record_history=True)
        elif action=="progress":
            check(set(command)=={"action","id"} and ident in nodes and nodes[ident]["kind"]=="folder","INVALID_COMMAND")
            result=bucket(self.file,revision,digest,{"action":"folderProgress","id":ident,
                            "showProgress":not nodes[ident]["showProgress"]},record_history=True)
        elif action=="move":
            check(set(command)=={"action","id","target","zone"} and ident in nodes,"INVALID_COMMAND")
            target=command["target"];zone=command["zone"];parent_ok(target)
            check(target!=ident and zone in ("inside","before","after") and
                  (target is not None or zone=="inside"),"INVALID_DESTINATION")
            parent=target if zone=="inside" else nodes[target]["parent"]
            siblings=children(parent,ident)
            pos=len(siblings) if zone=="inside" else next(i for i,n in enumerate(siblings) if n["id"]==target)+(zone=="after")
            result=bucket(self.file,revision,digest,{"action":"moveDirect","id":ident,"parentId":parent,"position":pos},record_history=True)
        else:check(False,"UNSUPPORTED_COMMAND")
        confirmed=self.snapshot()
        check(confirmed["revision"]==revision+1 and confirmed["digest"]==result["digest"],"READBACK_MISMATCH")
        return confirmed
