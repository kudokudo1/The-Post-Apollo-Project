"""Attachment primitives for the Notes JSON authority.

Caller MUST hold the existing authority lock. No standalone CLI, no deletion,
no activation. A staged interruption requires explicit recovery.
"""
import hashlib
import os
import re
import secrets
import stat
from contextlib import contextmanager

MAX_BYTES=2*1024*1024
MAX_ASSETS=64
MAX_TOTAL=16*1024*1024
REF=re.compile(r"asset:([0-9a-f]{64})\.(png|svg)")
NAME=re.compile(r"[0-9a-f]{64}\.(png|svg)")
STAGE=re.compile(r"\.stage-[0-9a-f]{32}")
class AttachmentRejected(ValueError):
    pass

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

@contextmanager
def directory_locked(root,create=False):
    path=root/"assets"
    if create:
        path.mkdir(mode=0o700,exist_ok=True)
        parent=os.open(root,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
        try: os.fsync(parent)
        finally: os.close(parent)
    try: fd=os.open(path,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
    except FileNotFoundError:
        yield None
        return
    try:
        info=os.fstat(fd)
        if info.st_uid!=os.getuid() or info.st_mode&0o077:
            raise AttachmentRejected("UNSAFE_ASSETS")
        yield fd
    finally: os.close(fd)

def read_locked(fd,name):
    if fd is None: raise AttachmentRejected("MISSING_ASSET")
    try: f=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK,dir_fd=fd)
    except FileNotFoundError: raise AttachmentRejected("MISSING_ASSET") from None
    with os.fdopen(f,"rb") as stream:
        st=os.fstat(stream.fileno())
        if not stat.S_ISREG(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o077 or st.st_nlink!=1 or not 0<st.st_size<=MAX_BYTES:
            raise AttachmentRejected("UNSAFE_ASSET")
        raw=stream.read(MAX_BYTES+1)
        end=os.fstat(stream.fileno())
        if len(raw)!=st.st_size or (st.st_size,st.st_mtime_ns,st.st_ctime_ns)!=(end.st_size,end.st_mtime_ns,end.st_ctime_ns):
            raise AttachmentRejected("ASSET_CHANGED")
        if sha(raw)!=name.split(".")[0]: raise AttachmentRejected("ASSET_INTEGRITY")
        return raw

def inventory_locked(fd):
    names=[]
    with os.scandir(fd) as entries:
        for entry in entries:
            names.append(entry.name)
            if len(names)>MAX_ASSETS*2: raise AttachmentRejected("INVENTORY_LIMIT")
    if any(STAGE.fullmatch(n) for n in names): raise AttachmentRejected("RECOVERY_REQUIRED")
    if any(not NAME.fullmatch(n) for n in names): raise AttachmentRejected("UNKNOWN_ENTRY")
    items={n:len(read_locked(fd,n)) for n in names}
    if len(items)>MAX_ASSETS or sum(items.values())>MAX_TOTAL: raise AttachmentRejected("INVENTORY_LIMIT")
    return items

def publish_locked(root,kind,raw,validate,*,checkpoint=None):
    validate(kind,raw)
    name=sha(raw)+"."+kind
    with directory_locked(root,True) as fd:
        items=inventory_locked(fd)
        if name in items:
            if read_locked(fd,name)!=raw: raise AttachmentRejected("ASSET_INTEGRITY")
            return "asset:"+name
        if len(items)>=MAX_ASSETS or sum(items.values())+len(raw)>MAX_TOTAL:
            raise AttachmentRejected("CAPACITY")
        stage=".stage-"+secrets.token_hex(16)
        file=os.open(stage,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600,dir_fd=fd)
        with os.fdopen(file,"wb") as stream:
            stream.write(raw);stream.flush();os.fsync(stream.fileno())
        os.fsync(fd)
        if checkpoint is not None: checkpoint("staged")
        os.link(stage,name,src_dir_fd=fd,dst_dir_fd=fd,follow_symlinks=False)
        os.fsync(fd)
        if checkpoint is not None: checkpoint("published")
        os.unlink(stage,dir_fd=fd)
        os.fsync(fd)
        if read_locked(fd,name)!=raw: raise OSError("attachment readback mismatch")
        return "asset:"+name

def resolve_locked(root,ref,validate):
    match=REF.fullmatch(ref) if type(ref) is str else None
    if not match: raise AttachmentRejected("INVALID_REF")
    with directory_locked(root) as fd:
        raw=read_locked(fd,match[1]+"."+match[2])
        validate(match[2],raw)
        return raw

def references(model):
    # Conservative reserved reference syntax, even within inert code.
    # A future editor must escape literal examples or use ordinary prose.
    refs=set()
    for note in model["notes"]:
        for match in REF.finditer(note["body"]):
            refs.add(match[0])
            if len(refs)>MAX_ASSETS: raise AttachmentRejected("REFERENCE_LIMIT")
    return refs

def validate_references_locked(root,model,validate):
    for ref in sorted(references(model)):
        resolve_locked(root,ref,validate)

def recovery_plan_locked(fd,validate):
    """Validate the entire inventory before removing any interrupted stages."""
    names=[]
    with os.scandir(fd) as entries:
        for entry in entries:
            names.append(entry.name)
            if len(names)>MAX_ASSETS*2: raise AttachmentRejected("INVENTORY_LIMIT")
    finals=[n for n in names if NAME.fullmatch(n)]
    stages=[n for n in names if STAGE.fullmatch(n)]
    if len(finals)+len(stages)!=len(names): raise AttachmentRejected("UNKNOWN_ENTRY")
    if len(finals)>MAX_ASSETS: raise AttachmentRejected("INVENTORY_LIMIT")
    seen={}
    total=0
    for name in finals+stages:
        file=os.open(name,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK,dir_fd=fd)
        with os.fdopen(file,"rb") as stream:
            st=os.fstat(stream.fileno())
            if not stat.S_ISREG(st.st_mode) or st.st_uid!=os.getuid() or st.st_mode&0o077 or st.st_nlink not in (1,2) or st.st_size>MAX_BYTES:
                raise AttachmentRejected("UNSAFE_ASSET")
            raw=stream.read(MAX_BYTES+1)
            end=os.fstat(stream.fileno())
            if len(raw)!=st.st_size or (st.st_size,st.st_mtime_ns,st.st_ctime_ns,st.st_nlink)!=(end.st_size,end.st_mtime_ns,end.st_ctime_ns,end.st_nlink):
                raise AttachmentRejected("ASSET_CHANGED")
            if name in finals:
                if sha(raw)!=name.split(".")[0]: raise AttachmentRejected("ASSET_INTEGRITY")
                validate(name.rsplit(".",1)[1],raw)
                total+=len(raw)
            seen.setdefault((st.st_dev,st.st_ino),[]).append((name,st.st_nlink))
    if total>MAX_TOTAL: raise AttachmentRejected("INVENTORY_LIMIT")
    for links in seen.values():
        if any(n!=len(links) for _,n in links): raise AttachmentRejected("UNSAFE_ASSET")
        if len(links)==2 and sum(bool(NAME.fullmatch(n)) for n,_ in links)!=1:
            raise AttachmentRejected("UNSAFE_ASSET")
    return sorted(stages)

def inspect_recovery_locked(root,validate):
    """Return a bounded review token for the exact validated staging inventory."""
    with directory_locked(root) as fd:
        stages=[] if fd is None else recovery_plan_locked(fd,validate)
        records=[]
        for name in stages:
            st=os.stat(name,dir_fd=fd,follow_symlinks=False)
            records.append((name,st.st_dev,st.st_ino,st.st_size,st.st_mtime_ns,st.st_ctime_ns,st.st_nlink))
        return {"stages":len(stages),"reviewHash":sha(repr(records).encode("ascii"))}

def recover_locked(root,validate,*,review_hash=None):
    """Explicit recovery; published assets are never deleted."""
    with directory_locked(root) as fd:
        if review_hash is not None and inspect_recovery_locked(root,validate)["reviewHash"]!=review_hash:
            raise AttachmentRejected("RECOVERY_REVIEW_CHANGED")
        if fd is None: return {"removedStages":0}
        stages=recovery_plan_locked(fd,validate)
        for name in stages:
            os.unlink(name,dir_fd=fd)
        if stages: os.fsync(fd)
        inventory_locked(fd)
        return {"removedStages":len(stages)}

def validate_new_references_locked(root,previous,model,validate):
    """Legacy-compatible admission: only unchanged old occurrences are exempt.

    Count occurrences per note ID and exact reference. Existing references
    with a published file are always checked, including during metadata edits.
    An old missing literal is not promoted to an attachment by this operation.
    """
    from collections import Counter
    def counts(doc):
        return Counter((note["id"],m[0]) for note in doc["notes"] for m in REF.finditer(note["body"]))
    old=counts(previous)
    new=counts(model)
    refs=references(model)
    required={ref for (note,ref),n in new.items() if n>old[(note,ref)]}
    with directory_locked(root) as fd:
        for ref in sorted(refs):
            match=REF.fullmatch(ref)
            name=match[1]+"."+match[2]
            if ref not in required:
                if fd is None: continue
                try: os.stat(name,dir_fd=fd,follow_symlinks=False)
                except FileNotFoundError: continue
            raw=read_locked(fd,name)
            validate(match[2],raw)
