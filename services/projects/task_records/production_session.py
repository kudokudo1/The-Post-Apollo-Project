"""Local-only production owner; admitted by the installed host, not a fixture.

No installer, migration, activation record creator or legacy JSON writer.
Cooperative same-user boundary: arbitrary code running as this user can
bypass an advisory lock. The root-owned deployment is the trust anchor.
"""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import secrets
import sqlite3
import stat
import time
from urllib.parse import quote

from .TaskHierarchySqliteR3c2 import check,m10l
from .TaskSharedAdmissionR3l3 import _CommandAdmission
from .TaskNotesImportR3l6 import _import_notes
from .TaskSharedRecoveryR3l8 import _preview,_recover_shared
from .owner_authority import acquire_owner_lock
from .observation import observe,identity,valid
from .custody import read_bytes
from .migration import plan

def digest(raw):return hashlib.sha256(raw).hexdigest()

def safe_directory(path):
    check(path.is_absolute() and path.resolve()==path,"NONCANONICAL_DATA_PATH")
    m10l._validator._owned_private_directory(path)

def safe_db(file):
    safe_directory(file.parent)
    for path in (file,Path(str(file)+"-wal"),Path(str(file)+"-shm"),Path(str(file)+"-journal")):
        if path!=file and not path.exists() and not path.is_symlink():continue
        s=path.lstat()
        check(stat.S_ISREG(s.st_mode) and s.st_uid==os.geteuid() and not s.st_mode&0o077
              and s.st_nlink==1 and not path.is_symlink(),"UNSAFE_DATABASE_FILE")

class _ProductionCommands(_CommandAdmission):
    def _notes(self,revision,digest,batch,now):
        return _import_notes(self.file,revision,digest,batch,now)
    def _review(self,revision,digest,method):
        return _preview(self.file,revision,digest,method)
    def _recover(self,revision,digest,method,target,confirmed):
        return _recover_shared(self.file,revision,digest,method,target,confirmed)

class ProductionSession:
    """Reuse the actual readback and command session, with a production ledger."""
    def __init__(self,activation,review,recheck,anchor):
        check(type(review) is dict and set(review)=={"confirmed","identity"}
              and review["confirmed"] is True and valid(review["identity"]),"EXACT_REVIEW_REQUIRED")
        check(valid(activation["origin"]) and activation["origin"]["revision"]==0,"INVALID_ORIGIN")
        self.data=Path(activation["dataDir"]);safe_directory(self.data)
        self.root=self.data/"tasks-sqlite-v1";safe_directory(self.root)
        self.file=self.root/"hierarchy-r3c2.db"
        self.origin=activation["origin"];self.source_digest=activation["sourceDigest"]
        self.recheck=recheck;self.anchor=anchor
        self.closed=False;self.lock=None;self.con=None;self.epoch=None
        self.owner=secrets.token_hex(24)
        try:
            recheck()
            self.lock=acquire_owner_lock(self.root/"writer-owner.lock")
            self.check_source()
            current=observe(self.file);self.last=identity(current)
            check(self.last==review["identity"],"REVIEW_BASELINE_CHANGED")
            self.adapter=_ProductionCommands(self.file,clock=lambda:time.time_ns()//1000000)
            self.adapter.baseline(self.last["revision"],self.last["digest"])
            self._attach(current)
        except BaseException:
            self.close();raise

    def check_source(self):
        self.recheck()
        safe_directory(self.data);safe_directory(self.root)
        raw=read_bytes(self.data/"apollo-hub-todo-v1.json")
        check(digest(raw)==self.source_digest and read_bytes(self.root/"source-export.backup")==raw,
              "FROZEN_SOURCE_CHANGED")
        backup=self.root/"baseline"/"hierarchy-r3c2.db"
        safe_db(backup);safe_db(self.file)
        before=observe(backup)
        check(identity(before)==self.origin,"BASELINE_BACKUP_CHANGED")
        # Independently compare migrated original to the baseline, once at
        # attachment. Later checks revalidate its pinned identity and bytes.
        if self.epoch is None:
            check(before["result"]["state"]==plan(raw)["state"]
                  and not before["history"]["undo"] and not before["history"]["redo"],"BASELINE_MIGRATION_MISMATCH")

    def _attach(self,current):
        path=self.root/"writer-owner.sqlite"
        # A missing ledger is only legal at the exact migration origin.
        # No silent reset when newer task records already exist.
        new=not path.exists() and not path.is_symlink()
        if new:
            check(self.last==self.origin,"MISSING_OWNER_LEDGER")
            fd=os.open(path,os.O_CREAT|os.O_EXCL|os.O_WRONLY|os.O_NOFOLLOW,0o600);os.close(fd)
        safe_db(path)
        self.con=sqlite3.connect("file:"+quote(str(path),safe="/")+"?mode=rw",uri=True,isolation_level=None,timeout=0.2)
        c=self.con
        c.row_factory=sqlite3.Row
        c.execute("PRAGMA synchronous=FULL")
        c.execute("BEGIN IMMEDIATE")
        try:
            if new:
                c.execute("""CREATE TABLE owner(singleton INTEGER PRIMARY KEY CHECK(singleton=1),
                    activation TEXT NOT NULL, epoch INTEGER NOT NULL, owner TEXT NOT NULL,
                    phase TEXT NOT NULL, last TEXT NOT NULL, pending TEXT)""")
                c.execute("INSERT INTO owner VALUES(1,?,0,?,'RECOVERY_REVIEW',?,NULL)",
                          (self.anchor,self.owner,self._wire(self.last)))
                c.execute("PRAGMA user_version=1")
            check(c.execute("PRAGMA user_version").fetchone()[0]==1,"UNSUPPORTED_OWNER_LEDGER")
            row=c.execute("SELECT * FROM owner WHERE singleton=1").fetchone()
            check(row is not None and row["activation"]==self.anchor
                  and row["phase"] in ("ACTIVE","RECOVERY_REVIEW")
                  and type(row["epoch"]) is int and 0<=row["epoch"]<999999999,"OWNER_LEDGER_CHANGED")
            previous=json.loads(row["last"]);check(valid(previous),"INVALID_LEDGER_IDENTITY")
            if row["pending"] is None:
                check(previous==self.last,"UNRESERVED_DATABASE_CHANGE")
            else:
                pending=json.loads(row["pending"])
                check(type(pending) is dict and set(pending)=={"baseline","request"}
                      and pending["baseline"]==previous and type(pending["request"]) is str
                      and len(pending["request"])==64,"INVALID_PENDING_RECORD")
                # Exact explicit new review required; one possible successor
                # is not an acknowledgment or attribution of a lost request.
                linked=any(stack and stack[-1]["revision"]==previous["revision"]
                           and m10l._hash(stack[-1])==previous["digest"]
                           for stack in (current["history"]["undo"],current["history"]["redo"]))
                check(self.last==previous or (self.last["revision"]==previous["revision"]+1
                      and self.last["digest"]!=previous["digest"] and linked),"DIVERGED_PENDING_WRITE")
            self.epoch=row["epoch"]+1
            c.execute("UPDATE owner SET epoch=?,owner=?,phase='ACTIVE',last=?,pending=NULL WHERE singleton=1",
                      (self.epoch,self.owner,self._wire(self.last)))
            c.commit()
        except BaseException:
            c.rollback();self.epoch=None;raise
        if new:
            fd=os.open(self.root,os.O_RDONLY|os.O_DIRECTORY)
            try:os.fsync(fd)
            finally:os.close(fd)

    @staticmethod
    def _wire(value):return json.dumps(value,sort_keys=True,separators=(",",":"),allow_nan=False)
    def _row(self):
        check(not self.closed and self.lock is not None and self.con is not None and self.epoch is not None,"OWNER_CLOSED")
        row=self.con.execute("SELECT * FROM owner WHERE singleton=1").fetchone()
        check(row is not None and row["activation"]==self.anchor and row["epoch"]==self.epoch
              and row["owner"]==self.owner and row["phase"]=="ACTIVE","OWNER_FENCE_CHANGED")
        return row
    def baseline(self,revision,digest):
        row=self._row()
        check(json.loads(row["last"])==self.last and row["pending"] is None,"OWNER_BASELINE_CHANGED")
        self.check_source()
        current=observe(self.file)
        check(identity(current)==self.last and revision==self.last["revision"] and digest==self.last["digest"],
              "STALE_OR_EXTERNAL_DATABASE_CHANGE")
        return current

    def _reserve(self,request):
        c=self.con;c.execute("BEGIN IMMEDIATE")
        try:
            row=self._row()
            check(row["pending"] is None and json.loads(row["last"])==self.last,"OWNER_BASELINE_CHANGED")
            pending={"baseline":self.last,"request":digest(self._wire(request).encode("utf-8"))}
            c.execute("UPDATE owner SET pending=? WHERE singleton=1",(self._wire(pending),))
            c.commit()
        except BaseException:c.rollback();raise

    def _settle(self,before,after):
        c=self.con;c.execute("BEGIN IMMEDIATE")
        try:
            row=self._row()
            check(row["pending"] is not None and json.loads(row["pending"])["baseline"]==before
                  and json.loads(row["last"])==before,"RESERVATION_CHANGED")
            c.execute("UPDATE owner SET last=?,pending=NULL WHERE singleton=1",(self._wire(after),))
            c.commit()
        except BaseException:c.rollback();raise

    def _perform(self,revision,digest_value,request,invoke,*,read_only=False,folder=False,notes=False):
        try:
            before=self.baseline(revision,digest_value)
            prior=self.last
            if not read_only:self._reserve(request)
            result=invoke()
            self.check_source()
            after=observe(self.file)
            if read_only:
                check(after==before,"REVIEW_CHANGED_SOURCE")
            else:
                check(after["result"]["state"]["revision"]==revision+1,"WRITE_NOT_CONFIRMED")
                if folder:
                    check(result["revision"]==revision+1 and result["digest"]==after["result"]["digest"],"WRITE_NOT_CONFIRMED")
                else:
                    check((result["result"] if notes else result)==after["result"],"WRITE_NOT_CONFIRMED")
                confirmed=identity(after)
                self._settle(prior,confirmed)
                self.last=confirmed
            return result
        except BaseException:
            self.close();raise

    def submit(self,surface,method,revision,digest,args):
        return self._perform(revision,digest,{"surface":surface,"method":method,"args":args},
            lambda:self.adapter.submit(surface,method,revision,digest,args),notes=surface=="NOTES")
    def project_edit(self,project_id,revision,digest,command):
        return self._perform(revision,digest,{"surface":"FOLDER","projectId":project_id,"command":command},
            lambda:self.adapter.project_edit(project_id,revision,digest,command),folder=True)
    def recovery_preview(self,revision,digest,method):
        return self._perform(revision,digest,{},lambda:self.adapter.recovery_preview(revision,digest,method),read_only=True)

    def close(self):
        if self.closed:return
        self.closed=True
        try:
            if self.con is not None:
                try:
                    if self.epoch is not None:
                        self.con.execute("UPDATE owner SET phase='RECOVERY_REVIEW' WHERE singleton=1 AND owner=? AND epoch=?",
                                         (self.owner,self.epoch))
                finally:self.con.close();self.con=None
        finally:
            if self.lock is not None:
                fcntl.flock(self.lock,fcntl.LOCK_UN);os.close(self.lock);self.lock=None

    def __enter__(self):return self
    def __exit__(self,*args):self.close()
