"""Disposable schema-3 online backup and independent restore-copy rehearsal.

Never selects a live path, activates a writer, overwrites a DB or rolls back
the legacy source. A logical digest is not an authenticated custody proof.
"""
import os
from pathlib import Path
import sqlite3
from urllib.parse import quote

from TaskHierarchySqliteR3c2 import connect,load,check,m10l
from TaskHierarchyHistoryR3i4 import history
from TaskHierarchySourceBackupR3c3 import paths,read_bytes,digest,plan

MARKER=b"R3L3_SYNTHETIC_ONLY\n"

def guard(root):
    check(isinstance(root,Path) and root.is_absolute()
          and root.parent==root.parent.resolve() and root.name.startswith("tasks-r3l3-"),"FIXTURE_ONLY")
    m10l._validator._owned_private_directory(root)
    check(read_bytes(root/"R3L3_TEST_ONLY")==MARKER,"FIXTURE_ONLY")

def inspect(con):
    current=load(con)
    h=history(con,current["digest"])
    check(con.execute("PRAGMA integrity_check").fetchone()[0]=="ok","INTEGRITY_FAILURE")
    return {"result":current,"history":h,"historyDigest":m10l._hash(h)}

def observe(file):
    con=connect(file)
    try:
        con.execute("BEGIN")
        return inspect(con)
    finally:con.close()

def sync_file(file):
    fd=os.open(file,os.O_RDONLY|os.O_NOFOLLOW)
    try:os.fsync(fd)
    finally:os.close(fd)
    fd=os.open(file.parent,os.O_RDONLY|os.O_DIRECTORY)
    try:os.fsync(fd)
    finally:os.close(fd)

def copy_database(source,destination,revision,expected_digest,expected_history_digest,stop_at=None):
    guard(source.parent);guard(destination.parent)
    check(source.name==destination.name=="hierarchy-r3c2.db" and source.parent!=destination.parent,"INDEPENDENT_COPY_REQUIRED")
    con=connect(source)
    try:
        con.execute("BEGIN")
        before=inspect(con)
        check(type(revision) is int and before["result"]["state"]["revision"]==revision
              and before["result"]["digest"]==expected_digest
              and before["historyDigest"]==expected_history_digest,"STALE_BACKUP_BASELINE")
        # Exclusive private destination; SQLite's online backup includes WAL
        # pages and the complete durable direct_history table.
        fd=os.open(destination,os.O_CREAT|os.O_EXCL|os.O_WRONLY|os.O_NOFOLLOW,0o600)
        os.close(fd)
        dest=sqlite3.connect("file:"+quote(str(destination),safe="/")+"?mode=rw",uri=True,timeout=0.2)
        try:
            dest.execute("PRAGMA synchronous=FULL")
            con.backup(dest)
        finally:dest.close()
        sync_file(destination)
        m10l._stop(stop_at,"after_copy")
        check(observe(destination)==before,"BACKUP_READBACK_MISMATCH")
    finally:con.close()
    # A changed source makes the copy historical, not a cutover-ready backup.
    check(observe(source)==before,"SOURCE_CHANGED_DURING_BACKUP")
    return {"revision":revision,"digest":expected_digest,"historyDigest":expected_history_digest,
            "verifiedCopy":True,"writeReady":False,"authorityChanged":False}

def legacy_rollback_review(root,expected_source_digest):
    guard(root)
    source,backup,db,receipt,recovered=paths(root)
    try:
        raw=read_bytes(source)
        check(digest(raw)==expected_source_digest and read_bytes(backup)==raw,"LEGACY_SOURCE_OR_BACKUP_CHANGED")
        initial=plan(raw)["state"]
        current=observe(db)
        if current["result"]["state"]!=initial or current["history"]["undo"] or current["history"]["redo"]:
            return {"eligible":False,"restore":False,"reason":"POST_CUTOVER_CHANGES_OR_HISTORY"}
        return {"eligible":True,"restore":False,"reason":"OPERATOR_REVIEW_REQUIRED"}
    except Exception:
        return {"eligible":False,"restore":False,"reason":"UNVERIFIED_SOURCE_OR_DATABASE"}
