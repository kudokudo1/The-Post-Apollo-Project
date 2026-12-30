"""Canonical JSON Notes owner: explicit one-destination append-only custody.
No backup data, restore, deletion, automatic retry or NAS authority.
"""
import json
import os
import re
import secrets
import stat

ATTEMPT="notes-pc-destination-attempt-v1.json"
RECEIPT="notes-pc-destination-receipt-v1.json"
MARKER=".post-apollo-notes-backup-custody-v1.json"
RETENTION="APPEND_ONLY_NO_AUTOMATIC_DELETE"
LIMIT=16384


def encode(value):
    return (json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=True)+"\n").encode("ascii")


def marker(plan,owner):
    return encode({"version":1,"owner":"notes","notebook":plan["notebook"],
                   "destinationId":plan["destinationId"],"retention":RETENTION,
                   "planSha256":owner.digest(encode(plan))})


def receipt(plan,owner):
    return encode({"version":1,"owner":"notes","plan":plan,
                   "markerSha256":owner.digest(marker(plan,owner))})


def review_scope(root,expected,owner,lock_marker):
    return owner.digest(owner.read_general_capture_snapshot_locked(root,expected,lock_marker))


def valid_plan(plan,owner,destination):
    if type(plan) is not dict or set(plan)!={"version","owner","notebook","destinationId","retention","sourceHash","snapshotSha256","directory"}:
        raise owner.Rejected("ENROLLMENT_PLAN_INVALID")
    if plan["version"]!=1 or plan["owner"]!="notes" or plan["retention"]!=RETENTION:
        raise owner.Rejected("ENROLLMENT_PLAN_INVALID")
    for key,pattern in (("notebook",r"nb-[0-9a-f]{32}"),("destinationId",r"dest-[0-9a-f]{32}"),
                        ("sourceHash",r"(?:ABSENT|[0-9a-f]{64})"),("snapshotSha256",r"[0-9a-f]{64}")):
        if type(plan[key]) is not str or not re.fullmatch(pattern,plan[key]):
            raise owner.Rejected("ENROLLMENT_PLAN_INVALID")
    directory=plan["directory"]
    if type(directory) is not dict or set(directory)!={"path","directoryIdentity"}:
        raise owner.Rejected("ENROLLMENT_PLAN_INVALID")
    destination.selected_path(directory["path"])
    identity=directory["directoryIdentity"]
    if (type(identity) is not dict or set(identity)!={"device","inode","mountId","filesystem"}
        or any(type(identity[k]) is not str or not re.fullmatch(r"[0-9]{1,20}",identity[k]) for k in ("device","inode","mountId"))
        or identity["filesystem"] not in destination.LOCAL_FILESYSTEMS):
        raise owner.Rejected("ENROLLMENT_PLAN_INVALID")
    return plan


def read_marker(fd,owner):
    try:
        handle=os.open(MARKER,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=fd)
    except FileNotFoundError:
        return None
    with os.fdopen(handle,"rb") as stream:
        a=os.fstat(stream.fileno())
        if not stat.S_ISREG(a.st_mode) or a.st_uid!=os.getuid() or a.st_mode&0o077 or a.st_nlink!=1 or a.st_size>LIMIT:
            raise owner.Rejected("ENROLLMENT_MARKER_UNSAFE")
        raw=stream.read(LIMIT+1)
        b=os.fstat(stream.fileno())
        if len(raw)!=a.st_size or (a.st_size,a.st_mtime_ns,a.st_ctime_ns)!=(b.st_size,b.st_mtime_ns,b.st_ctime_ns):
            raise owner.Rejected("ENROLLMENT_MARKER_CHANGED")
        return raw


def write_marker(fd,raw):
    handle=os.open(MARKER,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=fd)
    with os.fdopen(handle,"wb") as stream:
        stream.write(raw)
        stream.flush()
        os.fsync(stream.fileno())
    os.fsync(fd)


def prepare(root,expected,source,owner):
    destination=owner.sibling("local_backup_destination_review")
    # source is only the exact previous selected directory receipt.
    if type(source) is not dict or set(source)!={"path","directoryIdentity"}:
        raise owner.Rejected("ENROLLMENT_DIRECTORY_REVIEW_REQUIRED")
    with owner.ownership(root,initialize=False) as lock:
        if owner.exists(root/ATTEMPT) or owner.exists(root/RECEIPT):
            raise owner.Rejected("ENROLLMENT_HELD")
        snapshot=owner.read_general_capture_snapshot_locked(root,expected,lock)
        with destination.reviewed_directory(root,source["path"],len(snapshot)) as (fd,current):
            if current!=source or read_marker(fd,owner) is not None:
                raise owner.Rejected("ENROLLMENT_DIRECTORY_CHANGED_OR_HELD")
            plan={"version":1,"owner":"notes","notebook":"nb-"+secrets.token_hex(16),
                  "destinationId":"dest-"+secrets.token_hex(16),"retention":RETENTION,
                  "sourceHash":expected,"snapshotSha256":owner.digest(snapshot),"directory":current}
            valid_plan(plan,owner,destination)
            return {"plan":plan,"planSha256":owner.digest(encode(plan)),
                    "expectedReceiptSha256":owner.digest(receipt(plan,owner))}


def enroll(root,expected,source,owner,checkpoint=lambda phase:None):
    destination=owner.sibling("local_backup_destination_review")
    if type(source) is not dict or set(source)!={"plan","planSha256","expectedReceiptSha256","confirmed"} or source["confirmed"] is not True:
        raise owner.Rejected("ENROLLMENT_CONFIRMATION_REQUIRED")
    plan=valid_plan(source["plan"],owner,destination)
    raw=encode(plan)
    if (source["planSha256"]!=owner.digest(raw) or expected!=plan["sourceHash"]
        or source["expectedReceiptSha256"]!=owner.digest(receipt(plan,owner))):
        raise owner.Rejected("ENROLLMENT_PLAN_CHANGED")
    with owner.ownership(root,initialize=False) as lock:
        if owner.exists(root/ATTEMPT) or owner.exists(root/RECEIPT):
            raise owner.Rejected("ENROLLMENT_HELD")
        snapshot=owner.read_general_capture_snapshot_locked(root,expected,lock)
        if owner.digest(snapshot)!=plan["snapshotSha256"]:
            raise owner.Rejected("ENROLLMENT_SCOPE_CHANGED")
        with destination.reviewed_directory(root,plan["directory"]["path"],len(snapshot)) as (fd,current):
            if current!=plan["directory"] or read_marker(fd,owner) is not None:
                raise owner.Rejected("ENROLLMENT_DIRECTORY_CHANGED_OR_HELD")
            # Irrevocable original-operation record before any destination
            # mutation. Never erase it, adopt a marker, retry or move folders.
            owner.atomic(root,ATTEMPT,raw,expected=None)
            if owner.read_file(root/ATTEMPT,LIMIT,private=True)!=raw:
                raise owner.Rejected("ENROLLMENT_ATTEMPT_UNCONFIRMED")
            checkpoint("attempt")
            if review_scope(root,expected,owner,lock)!=plan["snapshotSha256"] or destination.verify_directory_fd(destination.selected_path(current["path"]),fd,len(snapshot))!=current:
                raise owner.Rejected("ENROLLMENT_SCOPE_OR_DIRECTORY_CHANGED")
            marked=marker(plan,owner)
            write_marker(fd,marked)
            checkpoint("marker")
            if (read_marker(fd,owner)!=marked or owner.read_file(root/ATTEMPT,LIMIT,private=True)!=raw
                    or review_scope(root,expected,owner,lock)!=plan["snapshotSha256"]
                    or destination.verify_directory_fd(destination.selected_path(current["path"]),fd,len(snapshot))!=current):
                raise owner.Rejected("ENROLLMENT_READBACK_UNCONFIRMED")
            committed=receipt(plan,owner)
            owner.atomic(root,RECEIPT,committed,expected=None)
            if owner.read_file(root/RECEIPT,LIMIT,private=True)!=committed:
                raise owner.Rejected("ENROLLMENT_RECEIPT_UNCONFIRMED")
            checkpoint("receipt")
    return status(root,owner)


def status(root,owner):
    destination=owner.sibling("local_backup_destination_review")
    out={"version":1,"owner":"notes","status":"HOLD","path":None,"receiptSha256":None,
         "retention":RETENTION,"canCapture":False,"canRestore":False,"canDelete":False}
    try:
        with owner.ownership(root,initialize=False):
            raw=owner.read_file(root/ATTEMPT,LIMIT,private=True)
            committed=owner.read_file(root/RECEIPT,LIMIT,private=True)
            if raw is None and committed is None:
                out["status"]="NOT_ENROLLED"
                return out
            if raw is None or committed is None:
                return out
            plan=valid_plan(owner.migration.decode(raw),owner,destination)
            if raw!=encode(plan) or committed!=receipt(plan,owner):
                return out
            with destination.reviewed_directory(root,plan["directory"]["path"],0) as (fd,current):
                prior=plan["directory"]["directoryIdentity"]
                now=current["directoryIdentity"]
                if (any(prior[k]!=now[k] for k in ("device","inode","filesystem"))
                    or read_marker(fd,owner)!=marker(plan,owner)
                    or owner.read_file(root/ATTEMPT,LIMIT,private=True)!=raw
                    or owner.read_file(root/RECEIPT,LIMIT,private=True)!=committed):
                    return out
                out.update(status="ENROLLED",path=current["path"],receiptSha256=owner.digest(committed))
                return out
    except (OSError,ValueError,TypeError,KeyError,RecursionError):
        return out
