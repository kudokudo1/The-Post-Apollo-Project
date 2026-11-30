"""N3e offline Notes migration rehearsal, no live path, no activation API.

Input is explicit legacy bytes and a caller-owned private disposable directory.
Keep original bytes even on failure; never resume or overwrite an earlier attempt.
This is not a concurrent-writer gate or a production recovery authority.
"""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import sqlite3
import stat

spec=importlib.util.spec_from_file_location("notes_records",Path(__file__).with_name("record_storage_candidate.py"))
store=importlib.util.module_from_spec(spec)
spec.loader.exec_module(store)
Rejected=store.Rejected
MAX_SOURCE=4*1048576
MAX_DB=64*1024*1024
MAX_RECEIPT=8192
NAMES={"source.json","backup.json","candidate.db","started.json","backup-verified.json","verified.json"}

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def pairs(items):
    result={}
    for key,value in items:
        if key in result:
            raise Rejected("DUPLICATE_JSON_KEY")
        result[key]=value
    return result

def constant(_):
    raise Rejected("INVALID_JSON_CONSTANT")

def decode(raw):
    try:
        return json.loads(raw.decode("utf-8",errors="strict"),object_pairs_hook=pairs,parse_constant=constant)
    except (UnicodeError,json.JSONDecodeError,RecursionError):
        raise Rejected("INVALID_JSON") from None

def legacy(raw):
    if type(raw) is not bytes or not 0<len(raw)<=MAX_SOURCE:
        raise Rejected("INVALID_SOURCE_BYTES")
    try:
        if store.units(raw.decode("utf-8"))>1048576:
            raise Rejected("LEGACY_FILE_LIMIT")
    except UnicodeError:
        raise Rejected("INVALID_SOURCE_UTF8") from None
    data=decode(raw)
    model=store.canonical(data)
    # Do not silently discard fields not understood by the new backend.
    v=data["version"]
    root={"version","nextId","notes"}|({"nextFolderId","folders"} if v>=2 else set())
    note={"id","title","body","revision","createdAtMs","updatedAtMs"}
    if v>=2: note.add("folderId")
    if v>=3: note.update(("favorite","tags"))
    if v>=4: note.add("links")
    if (set(data)!=root or any(set(n)!=note for n in data["notes"]) or
            any(set(f)!={"id","name","parentId","revision"} for f in data.get("folders",[]))):
        raise Rejected("UNKNOWN_SOURCE_FIELDS")
    return data,model

def directory(root):
    if not isinstance(root,Path) or not root.is_absolute() or root.resolve(strict=True)!=root:
        raise Rejected("EXPLICIT_PRIVATE_DIRECTORY_REQUIRED")
    st=root.lstat()
    if not stat.S_ISDIR(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o077:
        raise Rejected("EXPLICIT_PRIVATE_DIRECTORY_REQUIRED")
    return root

def sync_dir(root):
    fd=os.open(root,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
    try: os.fsync(fd)
    finally: os.close(fd)

def exclusive(path,raw):
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
    with os.fdopen(fd,"wb") as out:
        out.write(raw)
        out.flush()
        os.fsync(out.fileno())
    sync_dir(path.parent)

def read_private(path,limit):
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    with os.fdopen(fd,"rb") as inp:
        before=os.fstat(inp.fileno())
        if (not stat.S_ISREG(before.st_mode) or before.st_uid!=os.getuid()
                or before.st_mode&0o077 or before.st_nlink!=1 or before.st_size>limit):
            raise Rejected("UNSAFE_ARTIFACT")
        data=inp.read(limit+1)
        after=os.fstat(inp.fileno())
        if (len(data)!=before.st_size or len(data)>limit or
                (before.st_size,before.st_mtime_ns,before.st_ctime_ns)!=
                (after.st_size,after.st_mtime_ns,after.st_ctime_ns)):
            raise Rejected("ARTIFACT_CHANGED")
        return data

def receipt(root,name,data):
    exclusive(root/name,(json.dumps(data,sort_keys=True,separators=(",",":"))+"\n").encode("ascii"))

def verify_db(root,model):
    path=root/"candidate.db"
    # Read bytes before and after independent readback to detect changed candidate.
    before=read_private(path,MAX_DB)
    if any((root/("candidate.db"+suffix)).exists() for suffix in ("-wal","-shm","-journal")):
        raise Rejected("UNSETTLED_DATABASE")
    con=sqlite3.connect(path.as_uri()+"?mode=ro",uri=True,timeout=0.25)
    try:
        con.execute("PRAGMA query_only=ON")
        store.require_schema(con)
        if (con.execute("PRAGMA integrity_check").fetchall()!=[("ok",)]
                or con.execute("PRAGMA foreign_key_check").fetchone()
                or store.reconstruct(con)!=model):
            raise Rejected("RECORD_READBACK_MISMATCH")
        # Verify body count, index identity coverage and original model proof.
        expected={int(n["id"][1:]) for n in model["notes"]}
        indexed={x[0] for x in con.execute("SELECT rowid FROM note_search")}
        source=con.execute("SELECT source_hash FROM meta WHERE id=1").fetchone()
        if (indexed!=expected or con.execute("SELECT count(*) FROM bodies").fetchone()[0]!=len(expected)
                or source!=(store.digest(model),)):
            raise Rejected("RECORD_READBACK_MISMATCH")
    finally:
        con.close()
    after=read_private(path,MAX_DB)
    if after!=before:
        raise Rejected("ARTIFACT_CHANGED")
    return sha(after)

def rehearsal(root,source_bytes,checkpoint=lambda phase:None):
    root=directory(root)
    data,model=legacy(source_bytes)
    if any(root.iterdir()):
        raise Rejected("EMPTY_ATTEMPT_DIRECTORY_REQUIRED")
    identity={"protocol":1,"sourceBytes":len(source_bytes),"sourceSha256":sha(source_bytes),
              "modelSha256":store.digest(model),"notes":len(model["notes"]),
              "folders":len(model["folders"]),"liveWriteReady":False}
    receipt(root,"started.json",identity)
    checkpoint("STARTED")
    exclusive(root/"source.json",source_bytes)
    exclusive(root/"backup.json",source_bytes)
    if (read_private(root/"source.json",MAX_SOURCE)!=source_bytes or
            read_private(root/"backup.json",MAX_SOURCE)!=source_bytes):
        raise Rejected("BACKUP_READBACK_MISMATCH")
    receipt(root,"backup-verified.json",identity)
    checkpoint("BACKUP_VERIFIED")
    exclusive(root/"candidate.db",b"")
    con=sqlite3.connect(root/"candidate.db")
    try:
        con.execute("PRAGMA journal_mode=DELETE")
        con.execute("PRAGMA synchronous=FULL")
        store.rehearse_import(con,data)
    finally:
        con.close()
    sync_dir(root)
    checkpoint("CANDIDATE_COMMITTED")
    db_hash=verify_db(root,model)
    if (read_private(root/"source.json",MAX_SOURCE)!=source_bytes or
            read_private(root/"backup.json",MAX_SOURCE)!=source_bytes):
        raise Rejected("BACKUP_READBACK_MISMATCH")
    receipt(root,"verified.json",{**identity,"databaseSha256":db_hash})
    checkpoint("VERIFIED")
    return inspect(root)

def inspect(root):
    """Read-only restart disposition. No resume, repair, overwrite or activation."""
    result={"status":"RECOVERY_REVIEW","liveWriteReady":False,"backupVerified":False}
    try:
        root=directory(root)
        files={p.name for p in root.iterdir()}
        if not files<=NAMES|{"recovered.json"}:
            return result
        identity=decode(read_private(root/"started.json",MAX_RECEIPT))
        source=read_private(root/"source.json",MAX_SOURCE)
        backup=read_private(root/"backup.json",MAX_SOURCE)
        _,model=legacy(source)
        expected={"protocol":1,"sourceBytes":len(source),"sourceSha256":sha(source),
                  "modelSha256":store.digest(model),"notes":len(model["notes"]),
                  "folders":len(model["folders"]),"liveWriteReady":False}
        if identity!=expected or backup!=source or decode(
                read_private(root/"backup-verified.json",MAX_RECEIPT))!=expected:
            return result
        result["backupVerified"]=True
        # No activation even when verification succeeded. Reopen read-only every time.
        recorded=decode(read_private(root/"verified.json",MAX_RECEIPT))
        if files-{"recovered.json"}!=NAMES or recorded!={**expected,"databaseSha256":verify_db(root,model)}:
            return result
        return {**result,"status":"VERIFIED_CANDIDATE","notes":expected["notes"],
                "folders":expected["folders"],"sourceSha256":expected["sourceSha256"]}
    except (OSError,ValueError,TypeError,KeyError,sqlite3.Error):
        return result

def recover_copy(root,destination):
    """Explicit recovery export, never restore over an existing/live file."""
    root=directory(root)
    if not inspect(root)["backupVerified"]:
        raise Rejected("BACKUP_NOT_VERIFIED")
    if not isinstance(destination,Path) or destination.parent!=root or destination.name!="recovered.json":
        raise Rejected("DISPOSABLE_RECOVERY_DESTINATION_REQUIRED")
    raw=read_private(root/"backup.json",MAX_SOURCE)
    identity=decode(read_private(root/"backup-verified.json",MAX_RECEIPT))
    if sha(raw)!=identity["sourceSha256"]:
        raise Rejected("BACKUP_READBACK_MISMATCH")
    exclusive(destination,raw)
    if read_private(destination,MAX_SOURCE)!=raw:
        raise Rejected("RECOVERY_READBACK_MISMATCH")
    return {"status":"RECOVERY_COPY_VERIFIED","liveWriteReady":False,"sourceSha256":sha(raw)}
