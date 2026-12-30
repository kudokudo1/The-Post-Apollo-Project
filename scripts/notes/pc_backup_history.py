"""Append-only PC backup generations; same canonical JSON Notes writer.
Explicit review/confirm and exact enrolled custody. No recover/delete/retry.
"""
from contextlib import contextmanager
import os
import re
import secrets
import stat

REGISTRY="notes-pc-history-v1"
SNAPSHOT="snapshot.json"
LIMIT=16384
GENERATION=r"g-[0-9]{12}-[0-9a-f]{32}"
DIGEST=r"[0-9a-f]{64}"


def _match(value,pattern):
    return type(value) is str and re.fullmatch(pattern,value) is not None


def _plan_valid(p,owner):
    if type(p) is not dict or set(p)!={"version","owner","generation","sequence","previousReceiptSha256","enrollmentReceiptSha256","notebook","destinationId","path","directoryIdentity","sourceHash","snapshotSha256","snapshotBytes"}:
        raise owner.Rejected("BACKUP_PLAN_INVALID")
    if (p["version"]!=1 or p["owner"]!="notes" or not _match(p["generation"],GENERATION)
            or type(p["sequence"]) is not int or not 1<=p["sequence"]<=999999999999
            or int(p["generation"][2:14])!=p["sequence"]
            or not _match(p["previousReceiptSha256"],r"(?:ABSENT|[0-9a-f]{64})")
            or not _match(p["enrollmentReceiptSha256"],DIGEST) or not _match(p["notebook"],r"nb-[0-9a-f]{32}")
            or not _match(p["destinationId"],r"dest-[0-9a-f]{32}")
            or not _match(p["sourceHash"],r"(?:ABSENT|[0-9a-f]{64})") or not _match(p["snapshotSha256"],DIGEST)
            or type(p["snapshotBytes"]) is not int or not 0<p["snapshotBytes"]<=owner.MAX_ACTIVATION_BACKUP):
        raise owner.Rejected("BACKUP_PLAN_INVALID")
    d=owner.sibling("local_backup_destination_review")
    d.selected_path(p["path"])
    identity=p["directoryIdentity"]
    if (type(identity) is not dict or set(identity)!={"device","inode","mountId","filesystem"}
        or any(not _match(identity[k],r"[0-9]{1,20}") for k in ("device","inode","mountId"))
        or identity["filesystem"] not in d.LOCAL_FILESYSTEMS):
        raise owner.Rejected("BACKUP_PLAN_INVALID")
    return p


def _receipt(plan,e):
    return e.encode({"version":1,"owner":"notes","plan":plan,"artifact":SNAPSHOT})


@contextmanager
def _custody(root,owner,needed=0):
    """Caller already holds canonical lock. Pin and validate enrolled target."""
    e=owner.sibling("pc_destination_enrollment")
    d=owner.sibling("local_backup_destination_review")
    attempt=owner.read_file(root/e.ATTEMPT,e.LIMIT,private=True)
    committed=owner.read_file(root/e.RECEIPT,e.LIMIT,private=True)
    if attempt is None or committed is None:
        raise owner.Rejected("BACKUP_CUSTODY_UNCONFIRMED")
    original=e.valid_plan(owner.migration.decode(attempt),owner,d)
    if attempt!=e.encode(original) or committed!=e.receipt(original,owner):
        raise owner.Rejected("BACKUP_CUSTODY_UNCONFIRMED")
    with d.reviewed_directory(root,original["directory"]["path"],needed) as (fd,current):
        prior=original["directory"]["directoryIdentity"]
        now=current["directoryIdentity"]
        def exact(required=0):
            if (any(prior[k]!=now[k] for k in ("device","inode","filesystem"))
                or d.verify_directory_fd(d.selected_path(current["path"]),fd,required)!=current
                or e.read_marker(fd,owner)!=e.marker(original,owner)
                or owner.read_file(root/e.ATTEMPT,e.LIMIT,private=True)!=attempt
                or owner.read_file(root/e.RECEIPT,e.LIMIT,private=True)!=committed):
                raise owner.Rejected("BACKUP_CUSTODY_UNCONFIRMED")
        exact(needed)
        yield e,original,owner.digest(committed),fd,current,exact


def _registry(root,owner,create=False):
    path=root/REGISTRY
    if not owner.exists(path):
        if not create:return None
        path.mkdir(mode=0o700)
        owner.migration.sync_dir(root)
    return owner.migration.directory(path)


def _history(reg,owner,e,custody):
    """Read only named owner receipts; every original attempt must pair.
    Historical snapshots are verified independently on explicit inspection.
    """
    if reg is None:return []
    original,digest=custody
    names={p.name for p in reg.iterdir()}
    attempts=sorted(n[:-8] for n in names if re.fullmatch(GENERATION+r"\.attempt",n))
    if names!={g+suffix for g in attempts for suffix in (".attempt",".receipt")}:
        raise owner.Rejected("BACKUP_HISTORY_HOLD")
    rows=[]
    previous="ABSENT"
    for sequence,g in enumerate(attempts,1):
        raw=owner.read_file(reg/(g+".attempt"),LIMIT,private=True)
        got=owner.read_file(reg/(g+".receipt"),LIMIT,private=True)
        plan=_plan_valid(owner.migration.decode(raw),owner)
        if (raw!=e.encode(plan) or got!=_receipt(plan,e) or plan["generation"]!=g
            or plan["sequence"]!=sequence or plan["previousReceiptSha256"]!=previous
            or plan["enrollmentReceiptSha256"]!=digest or plan["notebook"]!=original["notebook"]
            or plan["destinationId"]!=original["destinationId"] or plan["path"]!=original["directory"]["path"]
            or any(plan["directoryIdentity"][k]!=original["directory"]["directoryIdentity"][k] for k in ("device","inode","filesystem"))):
            raise owner.Rejected("BACKUP_HISTORY_HOLD")
        previous=owner.digest(got)
        rows.append((plan,previous))
    return rows


@contextmanager
def _generation_fd(fd,g,owner):
    handle=os.open(g,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
    try:
        st=os.fstat(handle)
        d=owner.sibling("local_backup_destination_review")
        parent_mount=d.local_mount(fd)
        if (not stat.S_ISDIR(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o077
                or st.st_dev!=os.fstat(fd).st_dev or d.local_mount(handle)!=parent_mount):
            raise owner.Rejected("BACKUP_ARTIFACT_UNSAFE")
        def exact():
            now=os.stat(g,dir_fd=fd,follow_symlinks=False)
            if (now.st_dev,now.st_ino,now.st_uid,now.st_mode)!=(st.st_dev,st.st_ino,st.st_uid,st.st_mode):
                raise owner.Rejected("BACKUP_ARTIFACT_CHANGED")
            visible=os.open(g,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
            try:
                v=os.fstat(visible)
                if (v.st_dev,v.st_ino)!=(st.st_dev,st.st_ino) or d.local_mount(visible)!=parent_mount:
                    raise owner.Rejected("BACKUP_ARTIFACT_CHANGED")
            finally:os.close(visible)
        exact()
        yield handle,exact
    finally:
        os.close(handle)


def _artifact(fd,g,owner,p):
    with _generation_fd(fd,g,owner) as (handle,exact):
        if set(os.listdir(handle))!={SNAPSHOT}:
            raise owner.Rejected("BACKUP_ARTIFACT_SET_CHANGED")
        rawfd=os.open(SNAPSHOT,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=handle)
        with os.fdopen(rawfd,"rb") as stream:
            a=os.fstat(stream.fileno())
            if (not stat.S_ISREG(a.st_mode) or a.st_uid!=os.getuid() or a.st_mode&0o077 or a.st_nlink!=1
                or a.st_size!=p["snapshotBytes"]):
                raise owner.Rejected("BACKUP_ARTIFACT_UNSAFE")
            raw=stream.read(owner.MAX_ACTIVATION_BACKUP+1)
            b=os.fstat(stream.fileno())
            visible=os.stat(SNAPSHOT,dir_fd=handle,follow_symlinks=False)
            if (len(raw)!=a.st_size or owner.digest(raw)!=p["snapshotSha256"]
                or (a.st_dev,a.st_ino,a.st_size,a.st_mtime_ns,a.st_ctime_ns)!=(b.st_dev,b.st_ino,b.st_size,b.st_mtime_ns,b.st_ctime_ns)
                or (visible.st_dev,visible.st_ino,visible.st_size,visible.st_mtime_ns,visible.st_ctime_ns)!=(b.st_dev,b.st_ino,b.st_size,b.st_mtime_ns,b.st_ctime_ns)):
                raise owner.Rejected("BACKUP_ARTIFACT_CHANGED")
        exact()
        return True


def _write_artifact(fd,plan,snapshot,owner,checkpoint):
    g=plan["generation"]
    os.mkdir(g,mode=0o700,dir_fd=fd)
    os.fsync(fd)
    checkpoint("directory")
    with _generation_fd(fd,g,owner) as (handle,exact):
        rawfd=os.open(SNAPSHOT,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=handle)
        with os.fdopen(rawfd,"wb") as out:
            out.write(snapshot);out.flush();os.fsync(out.fileno())
        os.fsync(handle);exact()
    os.fsync(fd)
    checkpoint("artifact")


def prepare(root,expected,source,owner):
    if not _match(source,DIGEST):
        raise owner.Rejected("BACKUP_CUSTODY_REVIEW_REQUIRED")
    with owner.ownership(root,initialize=False) as lock:
        snapshot=owner.read_general_capture_snapshot_locked(root,expected,lock)
        with _custody(root,owner,len(snapshot)) as (e,original,receipt,fd,current,exact):
            if receipt!=source:raise owner.Rejected("BACKUP_CUSTODY_CHANGED")
            rows=_history(_registry(root,owner),owner,e,(original,receipt))
            if rows:_artifact(fd,rows[-1][0]["generation"],owner,rows[-1][0])
            sequence=len(rows)+1
            plan={"version":1,"owner":"notes","generation":f"g-{sequence:012d}-"+secrets.token_hex(16),
                  "sequence":sequence,"previousReceiptSha256":rows[-1][1] if rows else "ABSENT",
                  "enrollmentReceiptSha256":receipt,"notebook":original["notebook"],"destinationId":original["destinationId"],
                  "path":current["path"],"directoryIdentity":current["directoryIdentity"],"sourceHash":expected,
                  "snapshotSha256":owner.digest(snapshot),"snapshotBytes":len(snapshot)}
            _plan_valid(plan,owner);exact(len(snapshot))
            return {"plan":plan,"planSha256":owner.digest(e.encode(plan)),"expectedReceiptSha256":owner.digest(_receipt(plan,e))}


def capture(root,expected,source,owner,checkpoint=lambda phase:None):
    if type(source) is not dict or set(source)!={"plan","planSha256","expectedReceiptSha256","confirmed"} or source["confirmed"] is not True:
        raise owner.Rejected("BACKUP_CONFIRMATION_REQUIRED")
    p=_plan_valid(source["plan"],owner)
    if p["sourceHash"]!=expected:raise owner.Rejected("BACKUP_PLAN_CHANGED")
    with owner.ownership(root,initialize=False) as lock:
        snapshot=owner.read_general_capture_snapshot_locked(root,expected,lock)
        if len(snapshot)!=p["snapshotBytes"] or owner.digest(snapshot)!=p["snapshotSha256"]:
            raise owner.Rejected("BACKUP_SCOPE_CHANGED")
        with _custody(root,owner,len(snapshot)) as (e,original,receipt,fd,current,exact):
            raw=e.encode(p);committed=_receipt(p,e)
            if (owner.digest(raw)!=source["planSha256"] or owner.digest(committed)!=source["expectedReceiptSha256"]
                or receipt!=p["enrollmentReceiptSha256"] or original["notebook"]!=p["notebook"]
                or original["destinationId"]!=p["destinationId"] or current!={"path":p["path"],"directoryIdentity":p["directoryIdentity"]}):
                raise owner.Rejected("BACKUP_PLAN_CHANGED")
            reg=_registry(root,owner);rows=_history(reg,owner,e,(original,receipt))
            if (p["sequence"]!=len(rows)+1 or p["previousReceiptSha256"]!=(rows[-1][1] if rows else "ABSENT")):
                raise owner.Rejected("BACKUP_HISTORY_CHANGED")
            if rows:_artifact(fd,rows[-1][0]["generation"],owner,rows[-1][0])
            try:os.stat(p["generation"],dir_fd=fd,follow_symlinks=False)
            except FileNotFoundError:pass
            else:raise owner.Rejected("BACKUP_ARTIFACT_ALREADY_EXISTS")
            reg=_registry(root,owner,create=True)
            g=p["generation"]
            # Commit original before creating a destination directory.
            owner.atomic(reg,g+".attempt",raw,expected=None)
            if owner.read_file(reg/(g+".attempt"),LIMIT,private=True)!=raw:
                raise owner.Rejected("BACKUP_ATTEMPT_UNCONFIRMED")
            checkpoint("attempt")
            exact(len(snapshot))
            if owner.read_general_capture_snapshot_locked(root,expected,lock)!=snapshot:
                raise owner.Rejected("BACKUP_SCOPE_CHANGED")
            _write_artifact(fd,p,snapshot,owner,checkpoint)
            _artifact(fd,g,owner,p)
            checkpoint("readback")
            exact()
            if (owner.read_file(reg/(g+".attempt"),LIMIT,private=True)!=raw
                or owner.read_general_capture_snapshot_locked(root,expected,lock)!=snapshot):
                raise owner.Rejected("BACKUP_SCOPE_CHANGED")
            _artifact(fd,g,owner,p)
            owner.atomic(reg,g+".receipt",committed,expected=None)
            if owner.read_file(reg/(g+".receipt"),LIMIT,private=True)!=committed:
                raise owner.Rejected("BACKUP_RECEIPT_UNCONFIRMED")
            checkpoint("receipt")
    return inspect(root,g,owner)


def inspect(root,g,owner):
    """Exact selected generation (latest if null); chain metadata is not
    an assertion that all historical artifact bytes were re-read."""
    out={"version":1,"owner":"notes","status":"HOLD","count":0,"generation":None,"receiptSha256":None,
         "snapshotBytes":0,"sequence":0,"canRestore":False,"canDelete":False}
    try:
        if g is not None and not _match(g,GENERATION) and not(type(g) is int and 1<=g<=999999999999):return out
        with owner.ownership(root,initialize=False):
            with _custody(root,owner) as (e,original,digest,fd,current,exact):
                rows=_history(_registry(root,owner),owner,e,(original,digest))
                if not rows:
                    if g is None:out["status"]="EMPTY"
                    return out
                match=next((r for r in rows if r[0]["generation"]==g or r[0]["sequence"]==g),None) if g else rows[-1]
                if match is None:return out
                p,receipt=match
                _artifact(fd,p["generation"],owner,p);exact()
                if _history(_registry(root,owner),owner,e,(original,digest))!=rows:return out
                out.update(status="VERIFIED",count=len(rows),generation=p["generation"],receiptSha256=receipt,snapshotBytes=p["snapshotBytes"],sequence=p["sequence"])
                return out
    except (OSError,ValueError,TypeError,KeyError,RecursionError):
        return out
