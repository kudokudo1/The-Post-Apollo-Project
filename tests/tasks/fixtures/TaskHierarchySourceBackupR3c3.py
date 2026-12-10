"""Disposable source custody rehearsal, never a production migration tool."""
import hashlib
import json
import os
from pathlib import Path
import stat
import subprocess
from TaskHierarchySqliteR3c2 import initialize, read, check, m10l

LIMIT=1048576
def digest(raw):return hashlib.sha256(raw).hexdigest()

def paths(root):
    check(isinstance(root,Path) and root.is_absolute(),"EXPLICIT_FIXTURE_DIRECTORY")
    m10l._validator._owned_private_directory(root)
    return tuple(root/n for n in ("legacy-fixture.json","legacy-fixture.backup","hierarchy-r3c2.db","migration-receipt.json","recovered-fixture.json"))

def read_bytes(path,limit=LIMIT):
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    try:
        a=os.fstat(fd)
        check(stat.S_ISREG(a.st_mode) and a.st_uid==os.geteuid() and not stat.S_IMODE(a.st_mode)&0o077 and a.st_nlink==1,"UNSAFE_FIXTURE")
        with os.fdopen(os.dup(fd),"rb") as f:raw=f.read(limit+1)
        b=os.fstat(fd)
        check(len(raw)<=limit and (a.st_size,a.st_mtime_ns,a.st_ctime_ns)==(b.st_size,b.st_mtime_ns,b.st_ctime_ns),"SOURCE_CHANGED_OR_LIMIT")
        return raw
    finally:os.close(fd)

def write_new(path,raw):
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
    try:
        with os.fdopen(os.dup(fd),"wb") as f:
            f.write(raw);f.flush();os.fsync(f.fileno())
    finally:os.close(fd)
    directory=os.open(path.parent,os.O_RDONLY|os.O_DIRECTORY)
    try:os.fsync(directory)
    finally:os.close(directory)
    check(read_bytes(path,max(LIMIT,len(raw)))==raw,"FILE_READBACK_FAILED")

def plan(raw):
    # Reject non-UTF8 bytes rather than letting Node replace them.
    raw.decode("utf-8",errors="strict")
    result=subprocess.run(["node","tests/tasks/fixtures/hierarchy_r3c3_migration_oracle.cjs"],input=raw,capture_output=True,check=True,timeout=10)
    p=json.loads(result.stdout)
    check(p.get("ok") is True,"SOURCE_REJECTED")
    check(p["sourceDigest"]==digest(raw),"SOURCE_DIGEST_MISMATCH")
    return p

def legacy_projection(s):
    model=s["model"];origins={o["taskId"]:{k:v for k,v in o.items() if k!="taskId"} for o in s["origins"]}
    projects=[{k:v for k,v in p.items() if k not in ("family","remote","fields")} for p in model["projects"]]
    tasks=[]
    for t in model["tasks"]:
        item={k:v for k,v in t.items() if k not in ("remote","values")}
        if t["id"] in origins:item["noteOrigin"]=origins[t["id"]]
        tasks.append(item)
    return {"version":3,"nextId":model["nextId"],"nextProjectId":model["nextProjectId"],"projects":projects,"tasks":tasks}

def migrate(root,expected_source_digest,stop_at=None):
    source,backup,db,receipt,recovered=paths(root)
    check(not any(p.exists() or p.is_symlink() for p in (backup,db,receipt,recovered)),"EXISTING_MIGRATION_ARTIFACT")
    raw=read_bytes(source)
    check(digest(raw)==expected_source_digest,"STALE_SOURCE")
    p=plan(raw)
    write_new(backup,raw)
    m10l._stop(stop_at,"after_backup")
    check(read_bytes(source)==raw,"SOURCE_CHANGED")
    result=initialize(db,p["state"])
    m10l._stop(stop_at,"after_database")
    check(result==read(db) and legacy_projection(result["state"])==p["normalized"],"DATABASE_READBACK_FAILED")
    check(read_bytes(source)==raw and read_bytes(backup)==raw,"SOURCE_OR_BACKUP_CHANGED")
    info={"format":"r3c3-test-receipt","sourceDigest":digest(raw),"databaseDigest":result["digest"],"revision":0,"writeReady":False}
    write_new(receipt,json.dumps(info,sort_keys=True).encode("utf-8"))
    return info

def recover_copy(root,expected_source_digest):
    source,backup,db,receipt,recovered=paths(root)
    raw=read_bytes(backup)
    check(digest(raw)==expected_source_digest,"BACKUP_DIGEST_MISMATCH")
    p=plan(raw)
    # A newer or unreadable DB is never overwritten or treated as rollback-safe.
    # Even a successful recovery creates a separate file, never replaces source.
    if db.exists() or db.is_symlink():
        result=read(db)
        check(result["state"]==p["state"],"NEWER_DATABASE_REVIEW")
    if receipt.exists() or receipt.is_symlink():
        info=json.loads(read_bytes(receipt))
        check(info.get("sourceDigest")==expected_source_digest,"RECEIPT_MISMATCH")
        check(db.exists() and info.get("databaseDigest")==read(db)["digest"],"RECEIPT_DATABASE_MISMATCH")
    write_new(recovered,raw)
    return {"sourceDigest":digest(raw),"recoveredBytes":len(raw),"writeReady":False,"authorityChanged":False}
