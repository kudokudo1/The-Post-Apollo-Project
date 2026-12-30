"""Developer disposable fixture-only detached recovery materializer.

No CLI/UI writer or discovered path. Fixed private synthetic workspace roles.
A published candidate is not an active notebook or restore authorization.
"""
import base64
import ctypes
import errno
import os
import secrets
import stat

OWNER_ROLE="owner"
BACKUP_ROLE="pc-backups"
TARGET_ROLE="recovery-target"
SOURCE="source.json"
POLICY="source-owner-marker.json"
MANIFEST="candidate.json"
ASSETS="assets"


class Cancelled(Exception):pass


def _open_directory(fd,name,owner):
    handle=os.open(name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
    info=os.fstat(handle)
    d=owner.sibling("local_backup_destination_review")
    if (not stat.S_ISDIR(info.st_mode) or info.st_uid!=os.getuid() or info.st_mode&0o077
        or info.st_dev!=os.fstat(fd).st_dev or d.local_mount(handle)!=d.local_mount(fd)):
        os.close(handle);raise owner.Rejected("RECOVERY_CANDIDATE_UNSAFE")
    return handle


def _write(fd,name,raw):
    handle=os.open(name,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW|os.O_CLOEXEC,0o600,dir_fd=fd)
    with os.fdopen(handle,"wb") as stream:
        stream.write(raw);stream.flush();os.fsync(stream.fileno())
    os.fsync(fd)


def _read(fd,name,expected,owner):
    handle=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=fd)
    with os.fdopen(handle,"rb") as stream:
        s=os.fstat(stream.fileno())
        if (not stat.S_ISREG(s.st_mode) or s.st_uid!=os.getuid() or s.st_mode&0o077 or s.st_nlink!=1
            or s.st_size!=len(expected)):raise owner.Rejected("RECOVERY_CANDIDATE_UNSAFE")
        raw=stream.read(len(expected)+1)
        end=os.fstat(stream.fileno());visible=os.stat(name,dir_fd=fd,follow_symlinks=False)
        key=lambda a:(a.st_dev,a.st_ino,a.st_size,a.st_mtime_ns,a.st_ctime_ns,a.st_uid,a.st_mode,a.st_nlink)
        if raw!=expected or key(s)!=key(end) or key(end)!=key(visible):
            raise owner.Rejected("RECOVERY_CANDIDATE_READBACK_CHANGED")
        return raw


def _same_dir(parent,name,fd,owner):
    expected=os.fstat(fd);actual=os.stat(name,dir_fd=parent,follow_symlinks=False)
    if (expected.st_dev,expected.st_ino,expected.st_mode,expected.st_uid)!=(actual.st_dev,actual.st_ino,actual.st_mode,actual.st_uid):
        raise owner.Rejected("RECOVERY_CANDIDATE_DIRECTORY_CHANGED")


def _rename_noreplace(fd,stage,final):
    # Linux renameat2 is atomic and refuses an existing final name, including
    # an empty directory. No unsafe rename fallback.
    libc=ctypes.CDLL(None,use_errno=True)
    function=getattr(libc,"renameat2",None)
    if function is None:raise OSError(errno.ENOSYS,"No atomic no-replace rename")
    function.argtypes=(ctypes.c_int,ctypes.c_char_p,ctypes.c_int,ctypes.c_char_p,ctypes.c_uint)
    function.restype=ctypes.c_int
    if function(fd,os.fsencode(stage),fd,os.fsencode(final),1)!=0:
        error=ctypes.get_errno();raise OSError(error,os.strerror(error))


def _verify(fd,recipe,snap,raw,manifest,owner,e):
    expected={POLICY,MANIFEST,ASSETS}|({SOURCE} if snap["source"] is not None else set())
    if set(os.listdir(fd))!=expected:raise owner.Rejected("RECOVERY_CANDIDATE_SET_CHANGED")
    policy=_read(fd,POLICY,base64.b64decode(snap["owner"],validate=True),owner)
    source=None if snap["source"] is None else _read(fd,SOURCE,base64.b64decode(snap["source"],validate=True),owner)
    _read(fd,MANIFEST,manifest,owner)
    assets={}
    a=_open_directory(fd,ASSETS,owner)
    try:
        if set(os.listdir(a))!=set(snap["assets"]):raise owner.Rejected("RECOVERY_CANDIDATE_ASSETS_CHANGED")
        for name,value in snap["assets"].items():
            data=_read(a,name,base64.b64decode(value,validate=True),owner)
            assets[name]=base64.b64encode(data).decode("ascii")
        _same_dir(fd,ASSETS,a,owner)
    finally:os.close(a)
    reconstructed=e.encode({"version":1,"sourceHash":recipe["retained"]["sourceHash"],
        "source":None if source is None else base64.b64encode(source).decode("ascii"),
        "owner":base64.b64encode(policy).decode("ascii"),"assets":assets})
    if reconstructed!=raw:raise owner.Rejected("RECOVERY_CANDIDATE_SNAPSHOT_CHANGED")


def _safe_unlink(fd,name,owner):
    st=os.stat(name,dir_fd=fd,follow_symlinks=False)
    if not stat.S_ISREG(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o077 or st.st_nlink!=1:
        raise owner.Rejected("RECOVERY_CANDIDATE_CLEANUP_HOLD")
    os.unlink(name,dir_fd=fd)


def _cleanup(parent,stage,fd,expected,assets,owner):
    # Only remove exact newly created staging entries, never an unknown
    # object, an existing destination or a published candidate.
    _same_dir(parent,stage,fd,owner)
    if not set(os.listdir(fd))<=expected|{ASSETS}:raise owner.Rejected("RECOVERY_CANDIDATE_CLEANUP_HOLD")
    if ASSETS in os.listdir(fd):
        a=_open_directory(fd,ASSETS,owner)
        try:
            names=set(os.listdir(a))
            if not names<=set(assets):raise owner.Rejected("RECOVERY_CANDIDATE_CLEANUP_HOLD")
            for name in names:_safe_unlink(a,name,owner)
            os.fsync(a);_same_dir(fd,ASSETS,a,owner)
        finally:os.close(a)
        os.rmdir(ASSETS,dir_fd=fd)
    for name in os.listdir(fd):_safe_unlink(fd,name,owner)
    os.fsync(fd);_same_dir(parent,stage,fd,owner)
    os.rmdir(stage,dir_fd=parent);os.fsync(parent)


def materialize(workspace,expected,request,owner,*,cancelled=lambda:False,checkpoint=lambda phase:None):
    """Disposable explicit confirmation only; never reachable from owner CLI."""
    workspace=owner.migration.directory(workspace)
    if not workspace.name.startswith("notes-detached-fixture-"):
        raise owner.Rejected("DETACHED_FIXTURE_WORKSPACE_REQUIRED")
    root=owner.migration.directory(workspace/OWNER_ROLE)
    backup=owner.migration.directory(workspace/BACKUP_ROLE)
    target=owner.migration.directory(workspace/TARGET_ROLE)
    t=owner.sibling("pc_detached_recovery_target")
    p=owner.sibling("pc_recovery_preview")
    hold={"status":"HOLD","candidateReceiptSha256":None}
    if (type(request) is not dict or set(request)!={"selection","planSha256","target","targetSha256","confirmed"}
        or request["confirmed"] is not True or type(request["target"]) is not dict
        or request["target"].get("path")!=str(target)):
        return hold
    def built(recipe,digest,raw,actual_backup,revalidate,e):
        if digest!=request["planSha256"] or actual_backup!=str(backup):return hold
        required=len(raw)+65536;final="notes-recovery-"+digest
        with t.reviewed_target(root,actual_backup,str(target),required,owner) as (parent,current,exact):
            reviewed={"version":1,"mode":"DETACHED_TARGET_REVIEW_ONLY","planSha256":digest,
                "candidateName":final,"path":str(target),"directoryIdentity":current["directoryIdentity"],
                "requiredBytes":required,"preserveCurrent":True,"preserveHistory":True}
            if reviewed!=request["target"] or owner.digest(e.encode(reviewed))!=request["targetSha256"]:return hold
            t._absent(parent,final,owner);revalidate();exact(required)
            if cancelled():return {"status":"CANCELLED","candidateReceiptSha256":None}
            stage=".notes-recovery-stage-"+secrets.token_hex(16)
            os.mkdir(stage,mode=0o700,dir_fd=parent);os.fsync(parent)
            fd=_open_directory(parent,stage,owner);published=False
            snap=owner.migration.decode(raw)
            expected_files={POLICY,MANIFEST}|({SOURCE} if snap["source"] is not None else set())
            manifest=e.encode({"version":1,"mode":"DETACHED_CANDIDATE_ONLY","planSha256":digest,
                "targetSha256":request["targetSha256"],"retained":recipe["retained"],
                "generation":recipe["generation"],"receiptSha256":recipe["receiptSha256"],"activeOwner":False})
            def check(phase):
                checkpoint(phase)
                if cancelled():raise Cancelled()
            try:
                check("stage")
                _write(fd,POLICY,base64.b64decode(snap["owner"],validate=True))
                if snap["source"] is not None:_write(fd,SOURCE,base64.b64decode(snap["source"],validate=True))
                os.mkdir(ASSETS,mode=0o700,dir_fd=fd);os.fsync(fd)
                a=_open_directory(fd,ASSETS,owner)
                try:
                    for name,value in snap["assets"].items():
                        _write(a,name,base64.b64decode(value,validate=True));check("asset")
                    os.fsync(a);_same_dir(fd,ASSETS,a,owner)
                finally:os.close(a)
                _write(fd,MANIFEST,manifest)
                _verify(fd,recipe,snap,raw,manifest,owner,e)
                check("before_publish")
                revalidate();exact();_same_dir(parent,stage,fd,owner)
                _verify(fd,recipe,snap,raw,manifest,owner,e)
                if cancelled():raise Cancelled()
                _rename_noreplace(parent,stage,final);published=True;os.fsync(parent)
                _same_dir(parent,final,fd,owner);_verify(fd,recipe,snap,raw,manifest,owner,e)
                exact();revalidate()
                return {"status":"VERIFIED_DETACHED_CANDIDATE","candidateReceiptSha256":owner.digest(manifest)}
            except Cancelled:
                return {"status":"CANCELLED","candidateReceiptSha256":None}
            finally:
                try:
                    if not published:_cleanup(parent,stage,fd,expected_files,snap["assets"],owner)
                finally:os.close(fd)
    result=p.preview(root,expected,request["selection"],owner,plan_only=True,verified_consumer=built)
    return result if result.get("status") in ("CANCELLED","VERIFIED_DETACHED_CANDIDATE") else hold
