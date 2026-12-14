"""Read-only shared consumer projection using existing policy functions."""
from datetime import date
import json
from pathlib import Path
import subprocess
from .TaskHierarchySqliteR3c2 import check,validate

def legacy_projection(s):
    model=s["model"];origins={o["taskId"]:{k:v for k,v in o.items() if k!="taskId"} for o in s["origins"]}
    projects=[{k:v for k,v in p.items() if k not in ("family","remote","fields")} for p in model["projects"]]
    tasks=[]
    for t in model["tasks"]:
        item={k:v for k,v in t.items() if k not in ("remote","values")}
        if t["id"] in origins:item["noteOrigin"]=origins[t["id"]]
        tasks.append(item)
    return {"version":3,"nextId":model["nextId"],"nextProjectId":model["nextProjectId"],"projects":projects,"tasks":tasks}


def project(result,day):
    check(type(day) is str,"INVALID_CIVIL_DATE")
    try: parsed=date.fromisoformat(day)
    except ValueError:check(False,"INVALID_CIVIL_DATE")
    check(parsed.isoformat()==day,"INVALID_CIVIL_DATE")
    s=result["state"]
    validate(s)
    check(all(p["family"]=="normal" and not p["fields"] for p in s["model"]["projects"])
          and not s["model"]["operations"]
          and all(not t["values"] and t["remote"] is None for t in s["model"]["tasks"]),
          "UNREPRESENTABLE_SHARED_MODEL")
    payload={"document":legacy_projection(s),"revision":s["revision"],"digest":result["digest"],"day":day}
    p=subprocess.run(["node",str(Path(__file__).resolve().with_name("shared_projection_r3l1.cjs"))],
                     input=json.dumps(payload),text=True,capture_output=True,check=True,timeout=10)
    return json.loads(p.stdout)
