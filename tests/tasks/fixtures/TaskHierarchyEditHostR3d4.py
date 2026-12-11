"""Test-only Qt-facing host. Owns a disposable DB; never a live path."""
import copy
import tempfile
from pathlib import Path
from TaskHierarchySqliteR3c2 import initialize, read, validate, check, Error
from TaskHierarchyTransactionsR3c2b import mutate as bucket
from TaskLifecycleSqliteR3c2c import mutate as task

class Host:
    def __init__(self, baseline):
        self.directory=tempfile.TemporaryDirectory(prefix="tasks-r3d4-")
        self.file=Path(self.directory.name)/"hierarchy-r3c2.db"
        initialize(self.file,baseline)
        self.pending=None
    def close(self):
        self.pending=None
        self.directory.cleanup()
    def snapshot(self):
        result=read(self.file);s=result["state"];nodes=validate(s)
        records={t["id"]:t for t in s["model"]["tasks"]}
        records.update({b["id"]:b for b in s["buckets"]})
        groups={}
        for p in s["placements"]:
            groups.setdefault((nodes[p["id"]][0],p["parentId"]),[]).append(p)
        rows=[]
        def progress(done,total):
            return {"done":done,"total":total,"percent":done*100/total if total else None,
                    "complete":total>0 and done==total}
        def visit(p,depth):
            ident=p["id"];pid,kind=nodes[ident]
            row={**p,"kind":kind,"projectId":pid,"depth":depth,
                 "title":records[ident]["title"],"done":records[ident].get("done",False)}
            rows.append(row)
            children=sorted(groups.get((pid,ident),[]),key=lambda x:x["position"])
            done=total=0
            if kind=="task" and not children:
                done=int(row["done"]);total=1
            for child in children:
                d,t=visit(child,depth+1);done+=d;total+=t
            row["progress"]=progress(done,total)
            return done,total
        summaries=[];done=total=0
        for project in [{"id":None,"name":"UNASSIGNED"}]+s["model"]["projects"]:
            pid=project["id"];pd=pt=0
            for p in sorted(groups.get((pid,None),[]),key=lambda x:x["position"]):
                d,t=visit(p,0);pd+=d;pt+=t
            summaries.append({"id":pid,"name":project["name"],**progress(pd,pt)})
            done+=pd;total+=pt
        return {"revision":s["revision"],"digest":result["digest"],"rows":rows,
                "projects":summaries,"overall":progress(done,total),"writeReady":False}
    def review(self, proposal):
        self.pending=None
        snap=self.snapshot()
        check(type(proposal) is dict and set(proposal)=={"ok","writeReady","revision","request"}
              and proposal["ok"] is True and proposal["writeReady"] is False
              and type(proposal["revision"]) is int and proposal["revision"]==snap["revision"],"STALE_OR_INVALID_PREVIEW")
        q=proposal["request"]
        check(type(q) is dict and q.get("action") in ("createBucket","create","renameBucket","deleteBucket","delete","move","complete","renameTask","detachLastSubtask"),"UNSUPPORTED_PREVIEW")
        # Preview is not a permission. Actual policy validation runs inside transaction.
        self.pending=(snap["revision"],snap["digest"],copy.deepcopy(q))
        return {"status":"REVIEWED_FIXTURE_ONLY","writeReady":False}
    def cancel(self):
        self.pending=None
    def apply(self):
        check(self.pending is not None,"NO_REVIEWED_REQUEST")
        rev,digest,q=self.pending
        self.pending=None
        if q["action"] in ("create","delete","complete","renameTask","detachLastSubtask"):
            current=read(self.file)["state"]
            q["nowMs"]=max([1800000000000]+[t["updatedAtMs"] for t in current["model"]["tasks"]])+1
            result=task(self.file,rev,digest,q)
        else:
            result=bucket(self.file,rev,digest,q)
        snap=self.snapshot()
        check(snap["revision"]==rev+1 and snap["digest"]==result["digest"],"READBACK_MISMATCH")
        return snap
