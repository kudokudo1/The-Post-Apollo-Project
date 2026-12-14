"""Disposable atomic Notes import on the shared hierarchy authority."""
import copy
import json
from pathlib import Path
import subprocess

from .TaskHierarchySqliteR3c2 import connect,load,read,validate,check,m10l,MAX,MAX_AUTHORITY_REVISION
from .projection import legacy_projection
from .TaskHierarchyHistoryR3i4 import record

def import_notes(file,revision,digest,batch,now,stop_at=None):
    check(isinstance(file,Path) and file.is_absolute()
          and file.parent.resolve()==file.parent,"FIXTURE_ONLY")
    guards=(("tasks-r3l6-","R3L6_TEST_ONLY",b"R3L6_SYNTHETIC_ONLY\n"),
            ("tasks-r3l3-","R3L3_TEST_ONLY",b"R3L3_SYNTHETIC_ONLY\n"))
    check(any(file.parent.name.startswith(prefix) and (file.parent/marker).is_file()
              and (file.parent/marker).read_bytes()==value
              for prefix,marker,value in guards),"FIXTURE_ONLY")
    return _import_notes(file,revision,digest,batch,now,stop_at)

def _import_notes(file,revision,digest,batch,now,stop_at=None):
    # Internal transaction, callable only after the entry adapter's admission.
    check(type(now) is int and 1<=now<=MAX,"INVALID_TIME")
    check(type(batch) is dict,"INVALID_BATCH")
    raw=json.dumps(batch,ensure_ascii=True,allow_nan=False)
    check(len(raw)<=1048576,"INVALID_BATCH")
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        current=load(con);old=current["state"]
        check(type(revision) is int and revision==old["revision"] and digest==current["digest"],"STALE_BASELINE")
        check(revision<MAX_AUTHORITY_REVISION,"REVISION_EXHAUSTED")
        s=copy.deepcopy(old);model=s["model"];nodes=validate(s)
        check(all(p["family"]=="normal" and not p["fields"] for p in model["projects"])
              and not model["operations"] and all(not t["values"] and t["remote"] is None for t in model["tasks"]),
              "UNREPRESENTABLE_SHARED_MODEL")
        document=legacy_projection(old)
        result=subprocess.run(["node",str(Path(__file__).resolve().with_name("notes_import_r3l6.cjs"))],
                              input=json.dumps({"document":document,"batch":batch,"nowMs":now}),
                              text=True,capture_output=True,check=True,timeout=5)
        plan=json.loads(result.stdout)
        check(plan.get("ok") is True,plan.get("reason","POLICY_REFUSED"))
        expected=plan["document"]
        before=len(model["tasks"])
        check(expected["tasks"][:before]==document["tasks"] and expected["projects"]==document["projects"],
              "IMPORT_OVERWROTE_EXISTING")
        added=expected["tasks"][before:]
        check(len(added)==plan["added"] and len(added)>0,"INVALID_PLAN")
        pos=sum(p["parentId"] is None and nodes[p["id"]][0] is None for p in s["placements"])
        for i,item in enumerate(added):
            t={k:v for k,v in item.items() if k!="noteOrigin"}
            t.update(remote=None,values={})
            check(t["projectId"] is None,"IMPORT_NOT_UNASSIGNED")
            origin={"taskId":t["id"],**item["noteOrigin"]}
            p={"id":t["id"],"parentId":None,"position":pos+i}
            model["tasks"].append(t);s["origins"].append(origin);s["placements"].append(p)
            m10l._insert_task(con,t,before+i)
            con.execute("INSERT INTO origins VALUES(?,?,?,?)",
                        (origin["taskId"],origin["noteId"],origin["title"],origin["occurrence"]))
            con.execute("INSERT INTO placements VALUES(?,?,?,?)",(t["id"],None,None,p["position"]))
            m10l._stop(stop_at,"after_first_task" if i==0 else "after_later_task")
        model["nextId"]=expected["nextId"]
        s["origins"].sort(key=lambda o:o["taskId"]);s["placements"].sort(key=lambda p:p["id"])
        s["revision"]+=1;model["revision"]=s["revision"]
        validate(s)
        check(legacy_projection(s)==expected,"LEGACY_PROJECTION_MISMATCH")
        con.execute("UPDATE meta SET revision=?,next_id=?,model_hash=? WHERE singleton=1",
                    (model["revision"],model["nextId"],m10l._hash(model)))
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
    return {"result":confirmed,"added":plan["added"],"skipped":plan["skipped"]}
