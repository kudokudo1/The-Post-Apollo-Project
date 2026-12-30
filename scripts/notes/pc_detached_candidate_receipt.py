"""Shared detached candidate manifest and independent read-only byte verifier.

No restore/import/materialization authority; never returns source contents.
"""
import base64
import os
import stat
SOURCE="source.json"
POLICY="source-owner-marker.json"
MANIFEST="candidate.json"
ASSETS="assets"
MANIFEST_LIMIT=16384


def manifest(recipe,digest,target_digest,e):
    return e.encode({"version":1,"mode":"DETACHED_CANDIDATE_ONLY","planSha256":digest,
        "targetSha256":target_digest,"retained":recipe["retained"],"generation":recipe["generation"],
        "receiptSha256":recipe["receiptSha256"],"activeOwner":False})


def safe_directory(fd,name,owner):
    handle=os.open(name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=fd)
    try:
        info=os.fstat(handle);d=owner.sibling("local_backup_destination_review")
        if (not stat.S_ISDIR(info.st_mode) or info.st_uid!=os.getuid() or info.st_mode&0o077
            or info.st_dev!=os.fstat(fd).st_dev or d.local_mount(handle)!=d.local_mount(fd)):
            raise owner.Rejected("DETACHED_CANDIDATE_UNSAFE")
        same_directory(fd,name,handle,owner)
        return handle
    except BaseException:
        os.close(handle);raise


def same_directory(parent,name,fd,owner):
    a=os.fstat(fd);b=os.stat(name,dir_fd=parent,follow_symlinks=False)
    d=owner.sibling("local_backup_destination_review")
    def identity(s):return (s.st_dev,s.st_ino,s.st_mode,s.st_uid)
    if identity(a)!=identity(b):raise owner.Rejected("DETACHED_CANDIDATE_CHANGED")
    visible=os.open(name,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC,dir_fd=parent)
    try:
        if identity(os.fstat(visible))!=identity(a) or d.local_mount(visible)!=d.local_mount(fd):
            raise owner.Rejected("DETACHED_CANDIDATE_CHANGED")
    finally:os.close(visible)


def read_private(fd,name,limit,owner):
    handle=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK|os.O_CLOEXEC,dir_fd=fd)
    with os.fdopen(handle,"rb") as stream:
        a=os.fstat(stream.fileno())
        if (not stat.S_ISREG(a.st_mode) or a.st_uid!=os.getuid() or a.st_mode&0o077 or a.st_nlink!=1
            or not 0<a.st_size<=limit):
            raise owner.Rejected("DETACHED_CANDIDATE_UNSAFE")
        raw=stream.read(limit+1)
        b=os.fstat(stream.fileno());visible=os.stat(name,dir_fd=fd,follow_symlinks=False)
        key=lambda s:(s.st_dev,s.st_ino,s.st_size,s.st_mtime_ns,s.st_ctime_ns,s.st_uid,s.st_mode,s.st_nlink)
        if len(raw)!=a.st_size or key(a)!=key(b) or key(b)!=key(visible):
            raise owner.Rejected("DETACHED_CANDIDATE_CHANGED")
        return raw


def verify_fd(fd,expected_digest,target_digest,plan_digest,owner,e):
    h=owner.sibling("pc_backup_history")
    preview=owner.sibling("pc_recovery_preview")
    raw_manifest=read_private(fd,MANIFEST,MANIFEST_LIMIT,owner)
    if not h._match(expected_digest,h.DIGEST) or owner.digest(raw_manifest)!=expected_digest:
        raise owner.Rejected("DETACHED_CANDIDATE_RECEIPT_CHANGED")
    rec=owner.migration.decode(raw_manifest)
    if (type(rec) is not dict or set(rec)!={"version","mode","planSha256","targetSha256","retained","generation","receiptSha256","activeOwner"}
        or type(rec["version"]) is not int or rec["version"]!=1 or rec["mode"]!="DETACHED_CANDIDATE_ONLY"
        or rec["activeOwner"] is not False or rec["targetSha256"]!=target_digest or rec["planSha256"]!=plan_digest
        or not h._match(rec["generation"],h.GENERATION) or not h._match(rec["receiptSha256"],h.DIGEST)
        or e.encode(rec)!=raw_manifest):
        raise owner.Rejected("DETACHED_CANDIDATE_RECEIPT_INVALID")
    retained=rec["retained"]
    if (type(retained) is not dict or set(retained)!={"sourceHash","snapshotSha256","snapshotBytes","assetManifestSha256"}
        or not h._match(retained["sourceHash"],r"(?:ABSENT|[0-9a-f]{64})")
        or not h._match(retained["snapshotSha256"],h.DIGEST) or not h._match(retained["assetManifestSha256"],h.DIGEST)
        or type(retained["snapshotBytes"]) is not int or not 0<retained["snapshotBytes"]<=owner.MAX_ACTIVATION_BACKUP):
        raise owner.Rejected("DETACHED_CANDIDATE_RECEIPT_INVALID")
    expected={POLICY,MANIFEST,ASSETS}|({SOURCE} if retained["sourceHash"]!="ABSENT" else set())
    if set(os.listdir(fd))!=expected:raise owner.Rejected("DETACHED_CANDIDATE_SET_CHANGED")
    policy=read_private(fd,POLICY,4096,owner)
    source=None if retained["sourceHash"]=="ABSENT" else read_private(fd,SOURCE,owner.MAX_SOURCE,owner)
    storage=owner.attachment_storage;assets={};total=0
    a=safe_directory(fd,ASSETS,owner)
    try:
        names=os.listdir(a)
        if len(names)>storage.MAX_ASSETS or any(storage.NAME.fullmatch(n) is None for n in names):
            raise owner.Rejected("DETACHED_CANDIDATE_ASSET_SET_INVALID")
        for name in names:
            data=read_private(a,name,storage.MAX_BYTES,owner)
            total+=len(data)
            if total>storage.MAX_TOTAL:raise owner.Rejected("DETACHED_CANDIDATE_ASSET_LIMIT")
            assets[name]=base64.b64encode(data).decode("ascii")
        if set(os.listdir(a))!=set(names):raise owner.Rejected("DETACHED_CANDIDATE_CHANGED")
        same_directory(fd,ASSETS,a,owner)
    finally:os.close(a)
    reconstructed=e.encode({"version":1,"sourceHash":retained["sourceHash"],
        "source":None if source is None else base64.b64encode(source).decode("ascii"),
        "owner":base64.b64encode(policy).decode("ascii"),"assets":assets})
    if (len(reconstructed)!=retained["snapshotBytes"] or owner.digest(reconstructed)!=retained["snapshotSha256"]
        or owner.digest(e.encode(assets))!=retained["assetManifestSha256"]
        or read_private(fd,MANIFEST,MANIFEST_LIMIT,owner)!=raw_manifest or set(os.listdir(fd))!=expected):
        raise owner.Rejected("DETACHED_CANDIDATE_SNAPSHOT_CHANGED")
    decoded=preview._decode(reconstructed,retained["sourceHash"],owner,e)
    summary={"notes":len(decoded["model"]["notes"]),"folders":len(decoded["model"]["folders"]),
        "assets":len(decoded["assets"]),"assetBytes":decoded["assetBytes"],"references":decoded["references"],
        "sourceSchema":decoded["version"],"snapshotBytes":retained["snapshotBytes"],"snapshotSha256":retained["snapshotSha256"]}
    return reconstructed,summary,raw_manifest
