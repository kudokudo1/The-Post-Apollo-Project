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

from task_records.custody import read_bytes,write_new

def plan(raw):
    # Reject non-UTF8 bytes rather than letting Node replace them.
    raw.decode("utf-8",errors="strict")
    result=subprocess.run(["node","tests/tasks/fixtures/hierarchy_r3c3_migration_oracle.cjs"],input=raw,capture_output=True,check=True,timeout=10)
    p=json.loads(result.stdout)
    check(p.get("ok") is True,"SOURCE_REJECTED")
    check(p["sourceDigest"]==digest(raw),"SOURCE_DIGEST_MISMATCH")
    return p

from task_records.projection import legacy_projection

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
