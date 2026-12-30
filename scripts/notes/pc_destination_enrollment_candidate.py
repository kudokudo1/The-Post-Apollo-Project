"""Developer-only PC destination enrollment, existing Notes owner/fixture.

No CLI or production enrollment. Fixed existing disposable PC backup role,
not a new capture writer or storage authority. Exact owner-held receipt is
committed last; partial marker/uncertain attempts remain held, never adopted,
overwritten or deleted. Local exact-byte evidence, not authentication.
"""
from dataclasses import asdict
import os
from pathlib import Path
import re
import stat

import general_local_backup_candidate as capture
import json_writer_authority as owner
import local_backup_destination_review as destination

Rejected=owner.Rejected
MARKER=".post-apollo-notes-backup-custody-v1.json"
RECEIPT="notes-backup-pc-destination-candidate-v1.json"
RETENTION="APPEND_ONLY_NO_AUTOMATIC_DELETE"
MAX_RECORD=capture.MAX_RECEIPT


def _destination_id(value):
    if type(value) is not str or re.fullmatch(r"dest-[0-9a-f]{32}",value) is None:
        raise Rejected("DESTINATION_ID_REQUIRED")
    return value


def _identity(value):
    return (type(value) is dict and set(value)=={"device","inode","mountId","filesystem"}
            and all(type(value[k]) is str and re.fullmatch(r"[0-9]{1,20}",value[k])
                    for k in ("device","inode","mountId"))
            and value["filesystem"] in destination.LOCAL_FILESYSTEMS)


def _workspace_destination(workspace, path):
    root,notes=capture._workspace(workspace)
    # Match the already qualified general capture destination, and do not
    # silently turn this developer fixture into an arbitrary live writer.
    selected=destination.selected_path(path)
    if selected!=root/capture.PC_DIRECTORY:
        raise Rejected("DESTINATION_FIXTURE_ROLE_REQUIRED")
    return notes,selected


def _plan(notebook, identity_hash, destination_id, reviewed, directory):
    if not capture._valid_review(reviewed) or not capture.recovery._digest(identity_hash):
        raise Rejected("DESTINATION_SCOPE_REVIEW_REQUIRED")
    if type(directory) is not dict or set(directory)!={"path","directoryIdentity"} or not _identity(directory["directoryIdentity"]):
        raise Rejected("DESTINATION_REVIEW_REQUIRED")
    destination.selected_path(directory["path"])
    return {"version":1,"owner":"notes","notebook":capture._notebook(notebook),
        "notebookIdentitySha256":identity_hash,"destination":"pc-local",
        "destinationId":_destination_id(destination_id),"retention":RETENTION,
        "reviewedScope":asdict(reviewed),"directory":directory}


def _marker(plan):
    # No note bodies, source/asset locators, credentials or path in external
    # marker; random public custody identifiers and exact plan digest only.
    return capture._json({"version":1,"owner":"notes","notebook":plan["notebook"],
        "destinationId":plan["destinationId"],"retention":RETENTION,
        "planSha256":owner.digest(capture._json(plan))})


def _receipt(plan):
    return {"version":1,"owner":"notes","plan":plan,
            "markerSha256":owner.digest(_marker(plan))}


def plan_digest(plan):
    return owner.digest(capture._json(plan))


def expected_receipt_sha256(plan):
    return owner.digest(capture._json(_receipt(plan)))


def _decode_plan(plan):
    if type(plan) is not dict or set(plan)!={"version","owner","notebook","notebookIdentitySha256",
            "destination","destinationId","retention","reviewedScope","directory"}:
        raise Rejected("DESTINATION_PLAN_INVALID")
    try:
        review=capture.Review(**plan["reviewedScope"])
        canonical=_plan(plan["notebook"],plan["notebookIdentitySha256"],plan["destinationId"],
                        review,plan["directory"])
    except (KeyError,TypeError,ValueError):
        raise Rejected("DESTINATION_PLAN_INVALID") from None
    if capture._json(plan)!=capture._json(canonical):
        raise Rejected("DESTINATION_PLAN_INVALID")
    return review


def _marker_exists(fd):
    try:
        os.stat(MARKER,dir_fd=fd,follow_symlinks=False)
        return True
    except FileNotFoundError:
        return False


def _read_marker(fd):
    try: marker_fd=os.open(MARKER,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=fd)
    except FileNotFoundError: return None
    with os.fdopen(marker_fd,"rb") as inp:
        info=os.fstat(inp.fileno())
        if (not stat.S_ISREG(info.st_mode) or info.st_uid!=os.getuid() or info.st_nlink!=1
                or info.st_mode&0o077 or info.st_size>MAX_RECORD):
            raise Rejected("DESTINATION_MARKER_UNSAFE")
        raw=inp.read(MAX_RECORD+1)
        end=os.fstat(inp.fileno())
        if len(raw)!=info.st_size or len(raw)>MAX_RECORD or (info.st_size,info.st_mtime_ns,info.st_ctime_ns)!=(end.st_size,end.st_mtime_ns,end.st_ctime_ns):
            raise Rejected("DESTINATION_MARKER_CHANGED")
        return raw


def _write_marker(fd, raw):
    # Exclusive and FD-relative. Any partial artifact is held for explicit
    # review; no automatic recovery, cleanup, overwrite or retry.
    marker_fd=os.open(MARKER,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=fd)
    with os.fdopen(marker_fd,"wb") as out:
        out.write(raw)
        out.flush()
        os.fsync(out.fileno())
    os.fsync(fd)


def prepare(workspace, notebook, destination_id, reviewed, directory_review):
    """Read-only exact plan, no marker, receipt, capture or deletion."""
    if type(directory_review) is not dict or not capture._valid_review(reviewed):
        raise Rejected("DESTINATION_REVIEW_REQUIRED")
    notebook=capture._notebook(notebook)
    notes,path=_workspace_destination(workspace,directory_review.get("path"))
    with owner.ownership(notes,initialize=False) as marker:
        notebook_hash=capture._require_notebook_locked(notes,notebook)
        _,fresh=capture._read_review(notes,reviewed.source_sha256,marker)
        if fresh!=reviewed: raise Rejected("DESTINATION_SCOPE_CHANGED")
        with destination.reviewed_directory(notes,str(path),reviewed.snapshot_bytes) as (fd,current):
            if current!=directory_review: raise Rejected("DESTINATION_REVIEW_CHANGED")
            if owner.exists(notes/RECEIPT): raise Rejected("DESTINATION_ALREADY_ENROLLED")
            if _marker_exists(fd): raise Rejected("DESTINATION_MARKER_HELD")
            return _plan(notebook,notebook_hash,destination_id,reviewed,current)


def enroll(workspace, plan, reviewed_plan_sha256, *, confirmed=False, checkpoint=lambda phase:None):
    """Explicit developer fixture enrollment; owner receipt is commit point."""
    if confirmed is not True: raise Rejected("DESTINATION_CONFIRMATION_REQUIRED")
    reviewed=_decode_plan(plan)
    if not capture.recovery._digest(reviewed_plan_sha256) or plan_digest(plan)!=reviewed_plan_sha256:
        raise Rejected("DESTINATION_PLAN_CHANGED")
    notes,path=_workspace_destination(workspace,plan["directory"]["path"])
    with owner.ownership(notes,initialize=False) as marker:
        if capture._require_notebook_locked(notes,plan["notebook"])!=plan["notebookIdentitySha256"]:
            raise Rejected("BACKUP_NOTEBOOK_MISMATCH")
        _,fresh=capture._read_review(notes,reviewed.source_sha256,marker)
        if fresh!=reviewed: raise Rejected("DESTINATION_SCOPE_CHANGED")
        with destination.reviewed_directory(notes,str(path),reviewed.snapshot_bytes) as (fd,current):
            if current!=plan["directory"]: raise Rejected("DESTINATION_REVIEW_CHANGED")
            if owner.exists(notes/RECEIPT): raise Rejected("DESTINATION_ALREADY_ENROLLED")
            if _marker_exists(fd): raise Rejected("DESTINATION_MARKER_HELD")
            checkpoint("before_marker")
            _,fresh=capture._read_review(notes,reviewed.source_sha256,marker)
            if fresh!=reviewed: raise Rejected("DESTINATION_SCOPE_CHANGED")
            if destination.verify_directory_fd(path,fd,reviewed.snapshot_bytes)!=current:
                raise Rejected("DESTINATION_REVIEW_CHANGED")
            raw=_marker(plan)
            _write_marker(fd,raw)
            checkpoint("after_marker")
            if _read_marker(fd)!=raw: raise Rejected("DESTINATION_MARKER_CHANGED")
            if destination.verify_directory_fd(path,fd,reviewed.snapshot_bytes)!=current:
                raise Rejected("DESTINATION_REVIEW_CHANGED")
            _,fresh=capture._read_review(notes,reviewed.source_sha256,marker)
            if fresh!=reviewed: raise Rejected("DESTINATION_SCOPE_CHANGED")
            checkpoint("before_receipt")
            _,fresh=capture._read_review(notes,reviewed.source_sha256,marker)
            if fresh!=reviewed: raise Rejected("DESTINATION_SCOPE_CHANGED")
            if (_read_marker(fd)!=raw or
                    destination.verify_directory_fd(path,fd,reviewed.snapshot_bytes)!=current):
                raise Rejected("DESTINATION_REVIEW_CHANGED")
            if capture._require_notebook_locked(notes,plan["notebook"])!=plan["notebookIdentitySha256"]:
                raise Rejected("BACKUP_NOTEBOOK_MISMATCH")
            # The same owner's existing atomic primitive owns the only
            # commitment. No other writer or capture-generation receipt.
            receipt_bytes=capture._json(_receipt(plan))
            owner.atomic(notes,RECEIPT,receipt_bytes,expected=None)
            if owner.read_file(notes/RECEIPT,MAX_RECORD,private=True)!=receipt_bytes:
                raise Rejected("DESTINATION_RECEIPT_UNCONFIRMED")
            checkpoint("after_receipt")
            return expected_receipt_sha256(plan)


def inspect(workspace, notebook, destination_id, reviewed_receipt_sha256):
    """Restart reconciliation: exact retained receipt, then independent marker."""
    result={"status":"OWNER_RECEIPT_UNCONFIRMED","ownerReceiptVerified":False,
            "destinationMarkerVerified":False,"canCapture":False,"canRestore":False,
            "canDelete":False,"retention":RETENTION}
    if not capture.recovery._digest(reviewed_receipt_sha256): return result
    try:
        _,notes=capture._workspace(workspace)
        with owner.ownership(notes,initialize=False):
            notebook_hash=capture._require_notebook_locked(notes,notebook)
            raw=owner.read_file(notes/RECEIPT,MAX_RECORD,private=True)
            if raw is None or owner.digest(raw)!=reviewed_receipt_sha256: return result
            receipt=owner.migration.decode(raw)
            if type(receipt) is not dict or set(receipt)!={"version","owner","plan","markerSha256"}: return result
            plan=receipt["plan"]
            _decode_plan(plan)
            if (plan["notebook"]!=notebook or plan["notebookIdentitySha256"]!=notebook_hash
                    or plan["destinationId"]!=_destination_id(destination_id)
                    or capture._json(_receipt(plan))!=raw): return result
            result.update(status="DESTINATION_MARKER_UNCONFIRMED",ownerReceiptVerified=True)
            _,path=_workspace_destination(workspace,plan["directory"]["path"])
            try:
                with destination.reviewed_directory(notes,str(path),0) as (fd,current):
                    # mountId is historical attempt evidence, not a durable
                    # identity. Require exact dev/inode/type and marker on
                    # restart; a device reassignment is a conservative HOLD.
                    prior=plan["directory"]["directoryIdentity"]
                    now=current["directoryIdentity"]
                    if any(prior[k]!=now[k] for k in ("device","inode","filesystem")):
                        result["status"]="DESTINATION_IDENTITY_CHANGED"
                        return result
                    if _read_marker(fd)!=_marker(plan): return result
                    try:
                        owner_still_exact=(owner.read_file(notes/RECEIPT,MAX_RECORD,private=True)==raw
                            and capture._require_notebook_locked(notes,notebook)==notebook_hash)
                    except (OSError,ValueError,TypeError,KeyError):
                        owner_still_exact=False
                    if not owner_still_exact:
                        result.update(status="OWNER_RECEIPT_UNCONFIRMED",ownerReceiptVerified=False)
                        return result
                    result.update(status="ENROLLMENT_RECEIPT_AND_MARKER_VERIFIED",destinationMarkerVerified=True)
                    return result
            except (OSError,ValueError,TypeError,KeyError):
                return result
    except (OSError,ValueError,TypeError,KeyError,RecursionError):
        return result
