"""Disposable R3c.2 extension of M10l records. Never mounted by production."""
import copy
import importlib.util
import json
import os
from pathlib import Path
import re
import sqlite3
from urllib.parse import quote

_ROOT = Path(__file__).resolve().parents[3]
_spec = importlib.util.spec_from_file_location("r3c2_m10l", _ROOT / "services/projects/ExperimentalTaskSqliteRecordsV2.py")
m10l = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(m10l)
Error = m10l.StoreError
MAX = 9007199254740991
MAX_AUTHORITY_REVISION = 1000000000
DDL = (
    "CREATE TABLE hierarchy_meta (singleton INTEGER PRIMARY KEY CHECK(singleton=1), revision INTEGER NOT NULL, next_bucket_id INTEGER NOT NULL, digest TEXT NOT NULL)",
    "CREATE TABLE buckets (id TEXT PRIMARY KEY, position INTEGER NOT NULL UNIQUE, project_id TEXT REFERENCES projects(id), title TEXT NOT NULL, show_progress INTEGER NOT NULL DEFAULT 1 CHECK(show_progress IN (0,1)))",
    "CREATE TABLE origins (task_id TEXT PRIMARY KEY REFERENCES tasks(id), note_id TEXT NOT NULL, title TEXT NOT NULL, occurrence INTEGER NOT NULL)",
    "CREATE TABLE placements (id TEXT PRIMARY KEY, project_id TEXT REFERENCES projects(id), parent_id TEXT REFERENCES placements(id) DEFERRABLE INITIALLY DEFERRED, position INTEGER NOT NULL CHECK(position>=0))",
    "CREATE INDEX placement_parent_idx ON placements(project_id,parent_id,position)",
    "CREATE TABLE direct_history (singleton INTEGER PRIMARY KEY CHECK(singleton=1), anchor TEXT NOT NULL, undo_json TEXT NOT NULL, redo_json TEXT NOT NULL, digest TEXT NOT NULL)",
)
def check(condition, reason):
    if not condition:
        raise Error(reason)

def validate(s):
    check(type(s) is dict and set(s)=={"model","revision","nextBucketId","buckets","origins","placements"}, "INVALID_ENVELOPE")
    model=s["model"]
    m10l._validator.validate(model)
    check(type(s["revision"]) is int and 0<=s["revision"]<=MAX_AUTHORITY_REVISION and type(s["nextBucketId"]) is int and 1<=s["nextBucketId"]<=MAX,"INVALID_COUNTER")
    check(type(s["buckets"]) is list and len(s["buckets"])<=200 and type(s["origins"]) is list and type(s["placements"]) is list,"INVALID_COLLECTION")
    projects={None}|{p["id"] for p in model["projects"]}
    tasks={t["id"]:t for t in model["tasks"]}
    nodes={t["id"]:(t["projectId"],"task") for t in model["tasks"]}
    for b in s["buckets"]:
        check(type(b) is dict and (set(b)=={"id","projectId","title"} or (set(b)=={"id","projectId","title","showProgress"} and b["showProgress"] is False)) and type(b["id"]) is str and re.fullmatch(r"b[1-9][0-9]*",b["id"]) and len(b["id"])<=17 and int(b["id"][1:])<s["nextBucketId"] and b["id"] not in nodes and b["projectId"] in projects and m10l._validator._text(b["title"],160,True),"INVALID_BUCKET")
        nodes[b["id"]]=(b["projectId"],"bucket")
    seen=set()
    for o in s["origins"]:
        check(type(o) is dict and set(o)=={"taskId","noteId","title","occurrence"} and o["taskId"] in tasks and o["taskId"] not in seen and type(o["noteId"]) is str and re.fullmatch(r"n[1-9][0-9]{0,9}",o["noteId"]) and m10l._validator._text(o["title"],160,True) and type(o["occurrence"]) is int and 1<=o["occurrence"]<=128,"INVALID_ORIGIN")
        seen.add(o["taskId"])
    # Origins have no independent UI order; require stable task-id ordering.
    check([o["taskId"] for o in s["origins"]]==sorted(seen),"INVALID_ORIGIN_ORDER")
    check(s["revision"]==model["revision"],"REVISION_DIVERGENCE")
    check(len(s["placements"])==len(nodes),"PLACEMENT_COUNT")
    by_id={}; groups={}
    for p in s["placements"]:
        check(type(p) is dict and set(p)=={"id","parentId","position"} and p["id"] in nodes and p["id"] not in by_id and type(p["position"]) is int and p["position"]>=0,"INVALID_PLACEMENT")
        pid,kind=nodes[p["id"]]; parent=p["parentId"]
        if parent is not None:
            check(parent in nodes and nodes[parent][0]==pid,"INVALID_PARENT")
            check(not(kind=="bucket" and nodes[parent][1]=="task"),"BUCKET_UNDER_TASK")
        by_id[p["id"]]=p
        groups.setdefault((pid,parent),[]).append(p["position"])
    check([p["id"] for p in s["placements"]]==sorted(nodes),"INVALID_PLACEMENT_ORDER")
    for positions in groups.values():
        check(sorted(positions)==list(range(len(positions))),"INVALID_SIBLING_ORDER")
    for ident in nodes:
        cur=ident; visited=set()
        while cur is not None:
            check(cur not in visited and len(visited)<=8,"CYCLE_OR_DEPTH")
            visited.add(cur);cur=by_id[cur]["parentId"]
    return nodes

def connect(file, create=False, write=False):
    check(isinstance(file,Path) and file.is_absolute() and file.name=="hierarchy-r3c2.db","EXPLICIT_TEST_PATH_REQUIRED")
    m10l._validator._owned_private_directory(file.parent)
    check(not file.is_symlink(),"UNSAFE_LINK")
    if create:
        fd=os.open(file,os.O_CREAT|os.O_EXCL|os.O_WRONLY|getattr(os,"O_NOFOLLOW",0),0o600)
        os.close(fd)
    else:
        check(file.exists(),"DATABASE_ABSENT")
    m10l._validator._owned_private_file(file)
    con=sqlite3.connect("file:"+quote(str(file),safe="/")+"?mode="+("rw" if write or create else "ro"),uri=True,isolation_level=None,timeout=0.2)
    try:
        con.row_factory=sqlite3.Row
        con.execute("PRAGMA foreign_keys=ON")
        if create:
            con.execute("PRAGMA journal_mode=WAL")
        if write or create: con.execute("PRAGMA synchronous=FULL")
        check(con.execute("PRAGMA user_version").fetchone()[0]==(0 if create else 3),"UNSUPPORTED_SCHEMA")
        return con
    except BaseException:
        con.close();raise

def load(con):
    check(not con.execute("PRAGMA foreign_key_check").fetchall(),"FOREIGN_KEY_FAILURE")
    model=m10l._load(con)["document"]
    meta=con.execute("SELECT * FROM hierarchy_meta WHERE singleton=1").fetchone()
    check(meta is not None,"MISSING_HIERARCHY_META")
    s={"model":model,"revision":meta["revision"],"nextBucketId":meta["next_bucket_id"],
       "buckets":[{"id":r["id"],"projectId":r["project_id"],"title":r["title"]} for r in con.execute("SELECT * FROM buckets ORDER BY position")],
       "origins":[{"taskId":r["task_id"],"noteId":r["note_id"],"title":r["title"],"occurrence":r["occurrence"]} for r in con.execute("SELECT * FROM origins ORDER BY task_id")],
       "placements":[{"id":r["id"],"parentId":r["parent_id"],"position":r["position"]} for r in con.execute("SELECT * FROM placements ORDER BY id")]}
    # Default-visible folders retain their original canonical record shape.
    # Old disposable schema-3 files can still be read, without auto-upgrading.
    columns={r["name"] for r in con.execute("PRAGMA table_info(buckets)")}
    if "show_progress" in columns:
        preferences={r["id"]:r["show_progress"] for r in con.execute("SELECT id,show_progress FROM buckets")}
        for b in s["buckets"]:
            check(preferences[b["id"]] in (0,1),"INVALID_FOLDER_PREFERENCE")
            if preferences[b["id"]]==0:b["showProgress"]=False
    nodes=validate(s)
    for r in con.execute("SELECT id,project_id FROM placements"):
        check(r["project_id"]==nodes[r["id"]][0],"PLACEMENT_PROJECT_MISMATCH")
    digest=m10l._hash(s)
    check(digest==meta["digest"],"HIERARCHY_DIGEST_MISMATCH")
    return {"state":s,"digest":digest,"writeReady":False}

def read(file):
    con=connect(file)
    try:
        con.execute("BEGIN")
        return load(con)
    finally:
        con.close()

def initialize(file,s):
    nodes=validate(s)
    check(s["revision"]==s["model"]["revision"],"INITIAL_REVISION_REQUIRED")
    con=connect(file,create=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        for ddl in m10l.DDL+DDL: con.execute(ddl)
        model=s["model"]
        con.execute("INSERT INTO meta VALUES(1,?,?,?,?,?,?)",(model["version"],model["revision"],model["nextId"],model["nextProjectId"],model["nextOperationId"],m10l._hash(model)))
        for i,p in enumerate(model["projects"]): m10l._insert_project(con,p,i)
        for i,t in enumerate(model["tasks"]): m10l._insert_task(con,t,i)
        for i,o in enumerate(model["operations"]): m10l._insert_operation(con,o,i)
        for i,b in enumerate(s["buckets"]):
            con.execute("INSERT INTO buckets(id,position,project_id,title,show_progress) VALUES(?,?,?,?,?)",(b["id"],i,b["projectId"],b["title"],int(b.get("showProgress",True))))
        for o in s["origins"]:
            con.execute("INSERT INTO origins VALUES(?,?,?,?)",(o["taskId"],o["noteId"],o["title"],o["occurrence"]))
        for p in s["placements"]:
            con.execute("INSERT INTO placements VALUES(?,?,?,?)",(p["id"],nodes[p["id"]][0],p["parentId"],p["position"]))
        con.execute("INSERT INTO hierarchy_meta VALUES(1,?,?,?)",(s["revision"],s["nextBucketId"],m10l._hash(s)))
        con.execute("PRAGMA user_version=3")
        check(load(con)["state"]==s,"PRECOMMIT_READBACK")
        con.commit()
    finally:
        con.close()
    return read(file)

def reorder(file,expected_revision,expected_digest,ident,position,stop_at=None):
    """Same-parent reorder only; preserve all M10l content and journal rows."""
    con=connect(file,write=True)
    try:
        con.execute("BEGIN IMMEDIATE")
        current=load(con);s=current["state"]
        check(type(expected_revision) is int and expected_revision==s["revision"] and expected_digest==current["digest"],"STALE_BASELINE")
        check(not any(o["state"] in m10l.BLOCKED for o in s["model"]["operations"]),"RECOVERY_REVIEW")
        check(s["revision"]<MAX_AUTHORITY_REVISION,"REVISION_EXHAUSTED")
        nodes=validate(s)
        check(ident in nodes,"UNKNOWN_NODE")
        project_id=nodes[ident][0]
        check(not any(p["id"]==project_id and p["family"]=="git" for p in s["model"]["projects"]),"REMOTE_PROJECT_REVIEW")
        next_state=copy.deepcopy(s)
        target=next(p for p in next_state["placements"] if p["id"]==ident)
        siblings=sorted([p for p in next_state["placements"] if nodes[p["id"]][0]==project_id and p["parentId"]==target["parentId"]],key=lambda p:p["position"])
        check(type(position) is int and 0<=position<len(siblings),"INVALID_POSITION")
        check(position!=target["position"],"NO_CHANGE")
        siblings.remove(target);siblings.insert(position,target)
        for i,p in enumerate(siblings):
            p["position"]=i
            con.execute("UPDATE placements SET position=? WHERE id=?",(i,p["id"]))
        m10l._stop(stop_at,"after_placements")
        next_state["revision"]+=1
        next_state["model"]["revision"]=next_state["revision"]
        con.execute("UPDATE meta SET revision=?,model_hash=? WHERE singleton=1",(next_state["revision"],m10l._hash(next_state["model"])))
        digest=m10l._hash(next_state)
        con.execute("UPDATE hierarchy_meta SET revision=?,digest=? WHERE singleton=1",(next_state["revision"],digest))
        check(load(con)["state"]==next_state,"PRECOMMIT_READBACK")
        m10l._stop(stop_at,"before_commit")
        con.commit()
        m10l._stop(stop_at,"after_commit")
    finally:
        con.close()
    confirmed=read(file)
    check(confirmed["digest"]==digest and confirmed["state"]==next_state,"POSTCOMMIT_READBACK")
    return confirmed
