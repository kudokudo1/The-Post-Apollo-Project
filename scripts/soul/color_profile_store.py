"""Exact local ICC assets for Soul document color settings.

The existing canvas archive owner supplies its already verified asset
directory. Only an explicitly selected profile is admitted. Receipts and
document settings never contain the original filename or a mutable path.
"""
import hashlib
import os
import re
import stat
import tempfile
from color_profile_tone import valid as valid_tone
from color_profile_proof import checked_profile, transform, working_profile, load_icc, MAX_PROFILE, INTENTS, require

MAX_PROFILES=256
MAX_TOTAL=128*1024*1024

def ref(value):
    require(type(value) is dict and set(value)-{"tone"}=={"version","digest","name","space","intent"}
        and type(value["version"]) is int and value["version"]==1
        and type(value["digest"]) is str and re.fullmatch("[0-9a-f]{64}",value["digest"])
        and type(value["name"]) is str and 0<len(value["name"])<=96 and value["name"].isprintable()
        and type(value["space"]) is str and value["space"] in ("RGB","CMYK")
        and type(value["intent"]) is str and value["intent"] in INTENTS,
        "INVALID ICC PROFILE RECEIPT")
    require("tone" not in value or value["space"]=="CMYK" and valid_tone(value["tone"]),"INVALID CMYK TONAL CORRECTION")
    return value

def proof_ref(raw,intent,tone=None):
    from PIL import ImageCms
    try:_,name,space=transform(raw,intent)
    except ImageCms.PyCMSError:raise ValueError("ICC TRANSFORM REFUSED") from None
    return {"version":1,"digest":hashlib.sha256(raw).hexdigest(),
            "name":name,"space":space,"intent":intent,**({"tone":tone} if tone is not None else {})}

def working_ref(value):
    require(type(value) is dict and set(value)=={"version","digest","name","space"}
        and type(value["version"]) is int and value["version"]==1
        and type(value["digest"]) is str and re.fullmatch("[0-9a-f]{64}",value["digest"])
        and type(value["name"]) is str and 0<len(value["name"])<=96 and value["name"].isprintable()
        and value["space"]=="RGB","INVALID WORKING ICC RECEIPT")
    return value

def working_receipt(raw):
    from PIL import ImageCms
    try:_,_,name=working_profile(raw)
    except ImageCms.PyCMSError:raise ValueError("WORKING ICC TRANSFORM REFUSED") from None
    return {"version":1,"digest":hashlib.sha256(raw).hexdigest(),"name":name,"space":"RGB"}

def profile_folder(assets,create=False):
    path=assets/"profiles"
    if create:path.mkdir(mode=0o700,exist_ok=True)
    st=path.lstat()
    require(stat.S_ISDIR(st.st_mode) and not path.is_symlink() and st.st_uid==os.getuid()
            and not st.st_mode&0o022,"INVALID ICC ASSET DIRECTORY")
    return path

def raw_at(assets,digest):
    require(type(digest) is str and re.fullmatch("[0-9a-f]{64}",digest),"INVALID ICC DIGEST")
    path=profile_folder(assets)/(digest+".icc")
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    try:
        st=os.fstat(fd)
        require(stat.S_ISREG(st.st_mode) and st.st_uid==os.getuid() and 128<=st.st_size<=MAX_PROFILE,
                "INVALID ICC ASSET")
        with os.fdopen(fd,"rb",closefd=False) as stream:
            raw=stream.read(MAX_PROFILE+1)
        require(len(raw)==st.st_size and hashlib.sha256(raw).hexdigest()==digest,"ICC ASSET DIGEST MISMATCH")
        return raw,path
    finally:os.close(fd)

def verify(assets,value):
    q=ref(value)
    raw,path=raw_at(assets,q["digest"])
    require(proof_ref(raw,q["intent"],q.get("tone"))==q,"ICC ASSET RECEIPT MISMATCH")
    return path

def verify_working(assets,value):
    q=working_ref(value)
    raw,path=raw_at(assets,q["digest"])
    require(working_receipt(raw)==q,"WORKING ICC ASSET RECEIPT MISMATCH")
    return raw,path

def admit(assets,uri,intent,digest,tone=None):
    return admit_proof_bytes(assets,load_icc(uri),intent,digest,tone)

def admit_proof_bytes(assets,raw,intent,digest,tone=None):
    q=ref(proof_ref(raw,intent,tone))
    require(q["digest"]==digest,"ICC CHANGED // RESELECT PROFILE")
    write(assets,raw,digest)
    return q,verify(assets,q)

def admit_working(assets,uri):
    return admit_working_bytes(assets,load_icc(uri))

def admit_working_bytes(assets,raw):
    q=working_receipt(raw)
    write(assets,raw,q["digest"])
    _,path=verify_working(assets,q)
    return q,path

def write(assets,raw,digest):
    profiles=profile_folder(assets,True)
    path=profiles/(digest+".icc")
    if not path.exists() and not path.is_symlink():
        existing=[p for p in profiles.iterdir() if p.suffix==".icc"]
        require(len(existing)<MAX_PROFILES and sum(p.lstat().st_size for p in existing)+len(raw)<=MAX_TOTAL,
                "ICC ASSET LIBRARY LIMIT")
        fd,tmp=tempfile.mkstemp(prefix=".icc-",dir=profiles)
        try:
            with os.fdopen(fd,"wb") as f:
                f.write(raw);f.flush();os.fsync(f.fileno())
            try:os.link(tmp,path,follow_symlinks=False)
            except FileExistsError:pass
        finally:os.unlink(tmp)
        fd=os.open(profiles,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW)
        try:os.fsync(fd)
        finally:os.close(fd)
