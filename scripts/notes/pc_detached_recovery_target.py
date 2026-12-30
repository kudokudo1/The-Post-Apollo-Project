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
         "canMaterialize":False,"canRestore":False,"canWrite":False,"canDelete":False}
    if (type(source) is not dict or set(source)!={"selection","planSha256","path"}
        or not h._match(source["planSha256"],h.DIGEST) or type(source["path"]) is not str):
        return out
    def reviewed(recipe,digest,raw,backup,revalidate,e):
        if digest!=source["planSha256"]:return out
        # Conservative allowance for raw extracted bytes and metadata. The
        # archive has base64 overhead; never infer storage or grant writes.
        required=len(raw)+65536
        name="notes-recovery-"+digest
        with reviewed_target(root,backup,source["path"],required,owner) as (fd,current,exact):
            _absent(fd,name,owner)
            revalidate();exact(required);_absent(fd,name,owner)
            target={"version":1,"mode":"DETACHED_TARGET_REVIEW_ONLY","planSha256":digest,
                    "candidateName":name,"path":current["path"],"directoryIdentity":current["directoryIdentity"],
                    "requiredBytes":required,"preserveCurrent":True,"preserveHistory":True}
            return {**out,"status":"VERIFIED_TARGET","target":target,"targetSha256":owner.digest(e.encode(target))}
    result=p.preview(root,expected,source["selection"],owner,plan_only=True,verified_consumer=reviewed)
    return result if type(result) is dict and result.get("status")=="VERIFIED_TARGET" else out
