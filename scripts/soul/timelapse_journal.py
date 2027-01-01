"""Local Soul-owned long artwork recording. No desktop/media capture.
One transaction per immutable checkpoint, content-addressed marks, bounded
working set; session length depends on remaining local disk, not frame count.
The caller supplies the existing canvas owner root and exact frame validator.
"""
import copy
import hashlib
import json
import os
import pathlib
import re
import shutil
import sqlite3
import stat
import uuid
from contextlib import contextmanager

ID = re.compile(r"[a-f0-9]{32}\Z")
SHA = re.compile(r"[a-f0-9]{64}\Z")
ZERO = "0"*64
# This is a per-checkpoint/transport guard compatible with the existing canvas
# document bound. It is never a cumulative recording-size limit.
FRAME_BYTES = 2*1024*1024
MIN_RESERVE = 256*1024*1024
MAX_RESERVE = 1024*1024*1024

class Refused(ValueError):
    pass

def need(ok, reason):
    if not ok:raise Refused(reason)

def canon(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",",":"),allow_nan=False).encode("utf-8")

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def ref(record):
    need(type(record) is dict and set(record)=={"version","sessionId","frameCount","headSha256","enabled","paused"},"INVALID_TIMELAPSE_RECEIPT")
    need(record["version"]==2 and type(record["version"]) is int and type(record["enabled"]) is bool and type(record["paused"]) is bool,"INVALID_TIMELAPSE_RECEIPT")
    need(type(record["sessionId"]) is str and ID.fullmatch(record["sessionId"]),"INVALID_TIMELAPSE_SESSION")
    need(type(record["frameCount"]) is int and 0<=record["frameCount"]<2**53 and type(record["headSha256"]) is str and SHA.fullmatch(record["headSha256"]),"INVALID_TIMELAPSE_RECEIPT")
    need((record["frameCount"]==0)==(record["headSha256"]==ZERO),"INVALID_TIMELAPSE_RECEIPT")
    return record

def receipt(session,count,head,enabled=True,paused=False):
    return ref({"version":2,"sessionId":session,"frameCount":count,"headSha256":head,"enabled":enabled,"paused":paused})

def guarded_dir(root,create):
    root=pathlib.Path(root)
    need(root.is_absolute() and root.is_dir() and not root.is_symlink(),"UNSAFE_TIMELAPSE_ROOT")
    own=root.lstat();need(own.st_uid==os.getuid() and not own.st_mode&0o022,"UNSAFE_TIMELAPSE_ROOT")
    p=root/"timelapse"
    if create:p.mkdir(mode=0o700,exist_ok=True)
    need(p.is_dir() and not p.is_symlink(),"TIMELAPSE_MISSING")
    own=p.lstat();need(own.st_uid==os.getuid() and not own.st_mode&0o077,"UNSAFE_TIMELAPSE_ROOT")
    return p

def secure_regular(path):
    st=path.lstat()
    need(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and not st.st_mode&0o077 and st.st_nlink==1,"UNSAFE_TIMELAPSE_FILE")

class Journal:
    def __init__(self,root,validate,verify_assets=lambda _:None,usage=shutil.disk_usage):
        self.root=pathlib.Path(root);self.validate=validate;self.verify_assets=verify_assets;self.usage=usage
    def reserve(self,work_bytes):
        space=self.usage(self.root)
        reserve=max(MIN_RESERVE,min(MAX_RESERVE,space.total//20))
        need(space.free>=reserve+max(4*1024*1024,work_bytes*4),"TIMELAPSE_DISK_RESERVE // PREVIOUS CHECKPOINTS RETAINED")
    def path(self,session,create=False):
        need(type(session) is str and ID.fullmatch(session),"INVALID_TIMELAPSE_SESSION")
        p=guarded_dir(self.root,create)/(session+".sqlite3")
        if not create:
            need(p.exists() and not p.is_symlink(),"TIMELAPSE_MISSING")
            secure_regular(p)
        return p
    @contextmanager
    def db(self,path,write):
        secure_regular(path)
        # Guard SQLite's transient rollback journal as well as the main file.
        for suffix in ("-journal","-wal","-shm"):
            extra=pathlib.Path(str(path)+suffix)
            if extra.exists() or extra.is_symlink():secure_regular(extra)
        conn=sqlite3.connect(path.as_uri()+("?mode=rw" if write else "?mode=ro"),uri=True,timeout=2.5)
        try:
            conn.execute("PRAGMA trusted_schema=OFF")
            conn.execute("PRAGMA cache_size=-4096")
            conn.execute("PRAGMA mmap_size=0")
            if write:
                conn.execute("PRAGMA journal_mode=DELETE")
                conn.execute("PRAGMA synchronous=FULL")
                conn.execute("BEGIN IMMEDIATE")
            yield conn
            if write:conn.commit()
        except BaseException:
            if write:conn.rollback()
            raise
        finally:conn.close()
    def create(self):
        self.reserve(0)
        session=uuid.uuid4().hex
        path=self.path(session,True)
        fd=os.open(path,os.O_CREAT|os.O_EXCL|os.O_WRONLY|os.O_NOFOLLOW,0o600);os.close(fd)
        try:
            with self.db(path,True) as conn:
                conn.execute("CREATE TABLE state (slot INTEGER PRIMARY KEY CHECK(slot=1), count INTEGER NOT NULL, head TEXT NOT NULL)")
                conn.execute("CREATE TABLE marks (digest TEXT PRIMARY KEY, body BLOB NOT NULL) WITHOUT ROWID")
                conn.execute("CREATE TABLE frames (idx INTEGER PRIMARY KEY, head TEXT NOT NULL UNIQUE, previous TEXT NOT NULL, body BLOB NOT NULL)")
                conn.execute("INSERT INTO state VALUES (1,0,?)",(ZERO,))
            fd=os.open(path.parent,os.O_DIRECTORY)
            try:os.fsync(fd)
            finally:os.close(fd)
        except BaseException:
            # A known empty, newly created file with no published identity.
            path.unlink(missing_ok=True)
            raise
        return receipt(session,0,ZERO)
    def checkpoint(self,record):
        self.validate(record)
        need(len(record["frames"])==1,"TIMELAPSE_SINGLE_CHECKPOINT_REQUIRED")
        marks=record["marks"];encoded=[canon(m) for m in marks]
        digests=[sha(raw) for raw in encoded]
        frame=copy.deepcopy(record["frames"][0])
        for layer in frame["layers"]+frame["folders"]:
            for key in ("refs","maskRefs"):
                if key in layer:layer[key]=[digests[i] for i in layer[key]]
        raw=canon(frame)
        need(len(raw)+sum(map(len,encoded))<=FRAME_BYTES,"TIMELAPSE_CHECKPOINT_TOO_LARGE")
        self.verify_assets(marks)
        return raw,list(zip(digests,encoded))
    def _status(self,conn,session):
        row=conn.execute("SELECT count,head FROM state WHERE slot=1").fetchone()
        need(row is not None,"TIMELAPSE_STATE_MISSING")
        count,head=row
        current=receipt(session,count,head)
        if count:
            tip=conn.execute("SELECT head,previous,body FROM frames WHERE idx=?",(count-1,)).fetchone()
            need(tip is not None and tip[0]==head and sha(tip[1].encode()+tip[2])==head,"TIMELAPSE_HEAD_CORRUPT")
        return current
    def _prefix(self,conn,expected):
        expected=ref(expected)
        current=self._status(conn,expected["sessionId"])
        count=expected["frameCount"]
        need(count<=current["frameCount"],"TIMELAPSE_RECEIPT_AHEAD")
        if count:
            row=conn.execute("SELECT head,previous,body FROM frames WHERE idx=?",(count-1,)).fetchone()
            need(row is not None and row[0]==expected["headSha256"] and sha(row[1].encode()+row[2])==row[0],"TIMELAPSE_PREFIX_MISMATCH")
        return current
    def status(self,expected):
        with self.db(self.path(ref(expected)["sessionId"]),False) as conn:
            return self._prefix(conn,expected)
    def append(self,expected,checkpoint):
        expected=ref(expected)
        need(expected["enabled"] and not expected["paused"],"TIMELAPSE_NOT_RECORDING")
        raw,marks=self.checkpoint(checkpoint)
        self.reserve(len(raw)+sum(len(body) for _,body in marks))
        session=expected["sessionId"]
        try:
            with self.db(self.path(session),True) as conn:
                current=self._prefix(conn,expected)
                count=current["frameCount"];previous=current["headSha256"]
                need(count==expected["frameCount"] and previous==expected["headSha256"],"TIMELAPSE_CHANGED // REFRESH BEFORE RESUME")
                if count and conn.execute("SELECT body FROM frames WHERE idx=?",(count-1,)).fetchone()[0]==raw:
                    return current
                for digest,body in marks:
                    old=conn.execute("SELECT body FROM marks WHERE digest=?",(digest,)).fetchone()
                    if old is None:conn.execute("INSERT INTO marks VALUES (?,?)",(digest,body))
                    else:need(old[0]==body,"TIMELAPSE_MARK_CORRUPT")
                head=sha(previous.encode()+raw)
                conn.execute("INSERT INTO frames VALUES (?,?,?,?)",(count,head,previous,raw))
                conn.execute("UPDATE state SET count=?,head=? WHERE slot=1",(count+1,head))
                return receipt(session,count+1,head)
        except sqlite3.Error as exc:
            raise Refused("TIMELAPSE_STORAGE_WRITE_FAILED // PREVIOUS CHECKPOINTS RETAINED") from exc
    def frame(self,expected,index):
        expected=ref(expected)
        need(type(index) is int and 0<=index<expected["frameCount"],"TIMELAPSE_FRAME_INDEX")
        with self.db(self.path(expected["sessionId"]),False) as conn:
            self._prefix(conn,expected)
            row=conn.execute("SELECT head,previous,body FROM frames WHERE idx=?",(index,)).fetchone()
            need(row is not None and sha(row[1].encode()+row[2])==row[0],"TIMELAPSE_FRAME_CORRUPT")
            previous=ZERO if index==0 else (conn.execute("SELECT head FROM frames WHERE idx=?",(index-1,)).fetchone() or ("",))[0]
            need(previous==row[1],"TIMELAPSE_CHAIN_MISMATCH")
            frame=json.loads(row[2]);marks=[];lookup={}
            for layer in frame["layers"]+frame["folders"]:
                for key in ("refs","maskRefs"):
                    if key not in layer:continue
                    indexes=[]
                    for digest in layer[key]:
                        if digest not in lookup:
                            item=conn.execute("SELECT body FROM marks WHERE digest=?",(digest,)).fetchone()
                            need(item is not None and sha(item[0])==digest,"TIMELAPSE_MARK_CORRUPT")
                            lookup[digest]=len(marks);marks.append(json.loads(item[0]))
                        indexes.append(lookup[digest])
                    layer[key]=indexes
            record={"version":1,"enabled":True,"paused":False,"marks":marks,"frames":[frame]}
            self.validate(record)
            return {"record":record,"headSha256":row[0],"previousSha256":row[1]}
