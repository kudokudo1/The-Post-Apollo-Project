"""Offline production layout preparation, separate from activation.

The operator must close all legacy TASKS shell instances before running
this operation and keep them closed through the reviewed startup switch.
This function does not claim to observe or enforce that offline condition.
"""
import hashlib
import os
from pathlib import Path
from .TaskHierarchySqliteR3c2 import check,initialize
from .custody import read_bytes,write_new
from .migration import plan
from .observation import observe,identity
from .production_session import safe_directory

def sync_dir(path):
    fd=os.open(path,os.O_RDONLY|os.O_DIRECTORY)
    try:os.fsync(fd)
    finally:os.close(fd)

def prepare_offline(data,expected,generation,release_digest):
    safe_directory(data)
    source=data/"apollo-hub-todo-v1.json"
    raw=read_bytes(source)
    check(hashlib.sha256(raw).hexdigest()==expected,"STALE_SOURCE")
    p=plan(raw)
    root=data/"tasks-sqlite-v1"
    check(not root.exists() and not root.is_symlink(),"EXISTING_PRODUCTION_LAYOUT")
    root.mkdir(mode=0o700);sync_dir(data)
    baseline=root/"baseline"
    baseline.mkdir(mode=0o700);sync_dir(root)
    write_new(root/"source-export.backup",raw)
    db=root/"hierarchy-r3c2.db";backup=baseline/"hierarchy-r3c2.db"
    initialize(db,p["state"]);initialize(backup,p["state"])
    active=observe(db);original=observe(backup)
    check(active==original and active["result"]["state"]==p["state"]
          and not active["history"]["undo"] and not active["history"]["redo"],
          "MIGRATION_READBACK_FAILED")
    check(read_bytes(source)==raw==read_bytes(root/"source-export.backup"),"SOURCE_CHANGED")
    sync_dir(baseline);sync_dir(root);sync_dir(data)
    proposal={"format":"post-apollo-tasks-activation-v1","uid":os.geteuid(),
              "dataDir":str(data),"generation":generation,"releaseDigest":release_digest,
              "sourceDigest":expected,"origin":identity(active)}
    return {"proposal":proposal,"review":{"confirmed":False,"identity":identity(active)},
            "tasks":len(p["normalized"]["tasks"]),"projects":len(p["normalized"]["projects"]),
            "origins":len(p["state"]["origins"]),"writeReady":False,"activationAuthorized":False}
