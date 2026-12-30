"""Read-only explicit detached target review. No materialization entrypoint."""
from contextlib import contextmanager
import os


def _identity(path):
    s=path.stat()
    return (s.st_dev,s.st_ino)


def _overlap(a,b):
    # Canonical path checks plus identity ancestry (including a bind alias).
    aa=[a,*a.parents];bb=[b,*b.parents]
    return _identity(a) in {_identity(p) for p in bb} or _identity(b) in {_identity(p) for p in aa}


@contextmanager
def reviewed_target(root,backup,path,required,owner):
    d=owner.sibling("local_backup_destination_review")
    selected=d.selected_path(path);back=d.selected_path(backup)
    if _overlap(selected,root) or _overlap(selected,back):
        raise owner.Rejected("RECOVERY_TARGET_NOT_INDEPENDENT")
    with d.reviewed_directory(root,path,required) as (fd,current):
        def exact(needed=0):
            if (_overlap(selected,root) or _overlap(selected,back)
                or d.verify_directory_fd(selected,fd,needed)!=current):
                raise owner.Rejected("RECOVERY_TARGET_CHANGED")
        exact(required)
        yield fd,current,exact


def _absent(fd,name,owner):
    try:os.stat(name,dir_fd=fd,follow_symlinks=False)
    except FileNotFoundError:return
    raise owner.Rejected("RECOVERY_CANDIDATE_ALREADY_EXISTS")


def review(root,expected,source,owner):
    h=owner.sibling("pc_backup_history")
    p=owner.sibling("pc_recovery_preview")
    out={"version":1,"owner":"notes","status":"HOLD","target":None,"targetSha256":None,
         "expectedCandidateReceiptSha256":None,"canMaterialize":False,"canRestore":False,"canWrite":False,"canDelete":False}
    if (type(source) is not dict or set(source)!={"selection","planSha256","path"}
        or not h._match(source["planSha256"],h.DIGEST) or type(source["path"]) is not str):
        return out
    def reviewed(recipe,digest,raw,backup,revalidate,e):
        if digest!=source["planSha256"]:return out
        # Conservative allowance for raw extracted bytes and metadata. The
        # archive has base64 overhead; never infer storage or grant writes.
        required=len(raw)+65536
        name="notes-recovery-"+digest
        with reviewed_target(root,backup,source["path"],0,owner) as (fd,current,exact):
            status=_child_status(fd,name,owner)
            revalidate();exact(required if status=="ABSENT" else 0)
            if _child_status(fd,name,owner)!=status:return out
            target={"version":1,"mode":"DETACHED_TARGET_REVIEW_ONLY","planSha256":digest,
                    "candidateName":name,"path":current["path"],"directoryIdentity":current["directoryIdentity"],
                    "requiredBytes":required,"preserveCurrent":True,"preserveHistory":True}
            target_digest=owner.digest(e.encode(target))
            expected=owner.digest(owner.sibling("pc_detached_candidate_receipt").manifest(recipe,digest,target_digest,e))
            return {**out,"status":"VERIFIED_TARGET" if status=="ABSENT" else "EXISTING_TARGET",
                    "target":target,"targetSha256":target_digest,"expectedCandidateReceiptSha256":expected}
    result=p.preview(root,expected,source["selection"],owner,plan_only=True,verified_consumer=reviewed)
    return result if type(result) is dict and result.get("status") in ("VERIFIED_TARGET","EXISTING_TARGET") else out


def _child_status(fd,name,owner):
    try:os.stat(name,dir_fd=fd,follow_symlinks=False)
    except FileNotFoundError:return "ABSENT"
    shared=owner.sibling("pc_detached_candidate_receipt")
    handle=shared.safe_directory(fd,name,owner)
    os.close(handle)
    return "EXISTS"


def acknowledge(root,expected,source,owner):
    """Explicit inert acknowledgement of exact copy review, not consent to write."""
    out={"version":1,"owner":"notes","status":"HOLD","review":None,"reviewSha256":None,
         "canMaterialize":False,"canImport":False,"canRestore":False,"canDelete":False,"canWrite":False}
    if (type(source) is not dict or set(source)!={"selection","planSha256","target","targetSha256","expectedCandidateReceiptSha256","acknowledged"}
        or source["acknowledged"] is not True or type(source["target"]) is not dict):return out
    checked=review(root,expected,{"selection":source["selection"],"planSha256":source["planSha256"],"path":source["target"].get("path")},owner)
    if (checked["status"]!="VERIFIED_TARGET" or checked["target"]!=source["target"]
        or checked["targetSha256"]!=source["targetSha256"] or checked["expectedCandidateReceiptSha256"]!=source["expectedCandidateReceiptSha256"]):
        return out
    e=owner.sibling("pc_destination_enrollment")
    receipt={"version":1,"mode":"DETACHED_COPY_REVIEW_ONLY","planSha256":source["planSha256"],
        "targetSha256":source["targetSha256"],"expectedCandidateReceiptSha256":source["expectedCandidateReceiptSha256"],
        "requiresSeparateApproval":True,"preserveCurrent":True,"preserveHistory":True}
    return {**out,"status":"REVIEW_ACKNOWLEDGED","review":receipt,"reviewSha256":owner.digest(e.encode(receipt))}


def _target_valid(target,digest,owner,e):
    h=owner.sibling("pc_backup_history");d=owner.sibling("local_backup_destination_review")
    if (type(target) is not dict or set(target)!={"version","mode","planSha256","candidateName","path","directoryIdentity","requiredBytes","preserveCurrent","preserveHistory"}
        or type(target["version"]) is not int or target["version"]!=1 or target["mode"]!="DETACHED_TARGET_REVIEW_ONLY"
        or not h._match(target["planSha256"],h.DIGEST) or target["candidateName"]!="notes-recovery-"+target["planSha256"]
        or target["preserveCurrent"] is not True or target["preserveHistory"] is not True
        or type(target["requiredBytes"]) is not int or not 65536<target["requiredBytes"]<=owner.MAX_ACTIVATION_BACKUP+65536
        or owner.digest(e.encode(target))!=digest):raise owner.Rejected("DETACHED_TARGET_RECEIPT_INVALID")
    d.selected_path(target["path"])
    identity=target["directoryIdentity"]
    if (type(identity) is not dict or set(identity)!={"device","inode","filesystem","mountId"}
        or any(not h._match(identity[k],r"[0-9]{1,20}") for k in ("device","inode","mountId"))
        or identity["filesystem"] not in d.LOCAL_FILESYSTEMS):raise owner.Rejected("DETACHED_TARGET_RECEIPT_INVALID")


def inspect_candidate(root,source,owner):
    """Independent read-only candidate import review from an exact retained
    target and expected candidate receipt. Never reads current source bodies
    or depends on the continued availability of the original backup.
    """
    out={"version":1,"owner":"notes","status":"HOLD","candidateReceiptSha256":None,"summary":None,
         "canMaterialize":False,"canImport":False,"canRestore":False,"canDelete":False,"canWrite":False}
    h=owner.sibling("pc_backup_history");e=owner.sibling("pc_destination_enrollment")
    d=owner.sibling("local_backup_destination_review");shared=owner.sibling("pc_detached_candidate_receipt")
    try:
        if (type(source) is not dict or set(source)!={"target","targetSha256","expectedCandidateReceiptSha256"}
            or not h._match(source["targetSha256"],h.DIGEST) or not h._match(source["expectedCandidateReceiptSha256"],h.DIGEST)):return out
        target=source["target"];digest=source["targetSha256"];expected=source["expectedCandidateReceiptSha256"]
        _target_valid(target,digest,owner,e)
        with owner.ownership(root,initialize=False):
            with d.reviewed_directory(root,target["path"],0) as (fd,current):
                # A mount ID may change on restart; exact stable directory
                # identity and current verified local mount remain required.
                prior=target["directoryIdentity"];now=current["directoryIdentity"]
                if any(prior[k]!=now[k] for k in ("device","inode","filesystem")):return out
                name=target["candidateName"]
                if _child_status(fd,name,owner)=="ABSENT":
                    if (d.verify_directory_fd(d.selected_path(target["path"]),fd,0)!=current
                        or _child_status(fd,name,owner)!="ABSENT"):return out
                    return {**out,"status":"NOT_PRESENT"}
                handle=shared.safe_directory(fd,name,owner)
                try:
                    raw,summary,manifest=shared.verify_fd(handle,expected,digest,target["planSha256"],owner,e)
                    again,checked,receipt=shared.verify_fd(handle,expected,digest,target["planSha256"],owner,e)
                    if (again!=raw or checked!=summary or receipt!=manifest
                        or d.verify_directory_fd(d.selected_path(target["path"]),fd,0)!=current):return out
                    shared.same_directory(fd,name,handle,owner)
                    return {**out,"status":"VERIFIED_IMPORT_REVIEW","candidateReceiptSha256":expected,"summary":summary}
                finally:os.close(handle)
    except (OSError,ValueError,TypeError,KeyError,UnicodeError,RecursionError):
        return out
