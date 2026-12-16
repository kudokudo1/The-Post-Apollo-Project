#!/usr/bin/env python3
"""Production TASKS launch boundary. Admin-installed only; no installer.

Trust the OS administrator and the installed runtime, not the mutable
checkout, argv, environment, fixture markers, or an echoed host identity.
"""
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import sys

RELEASE=Path("/var/lib/post-apollo/tasks-release")
POLICY=Path("/etc/post-apollo/tasks-release.json")
ENTRY="services/projects/TaskProductionHost.py"
SHA=re.compile(r"[0-9a-f]{64}")
MAX_FILE=16*1024*1024
MAX_MANIFEST=1024*1024

def require(ok,reason):
    if not ok:raise RuntimeError(reason)

def unique(pairs):
    value={}
    for k,v in pairs:
        require(k not in value,"DUPLICATE_KEY")
        value[k]=v
    return value

def root_chain(path):
    require(path.is_absolute() and path.resolve()==path,"NONCANONICAL_TRUST_PATH")
    for parent in reversed(path.parents):
        s=parent.lstat()
        require(stat.S_ISDIR(s.st_mode) and s.st_uid==0 and not s.st_mode&0o022,"UNTRUSTED_PARENT")

def trusted_bytes(path,limit=MAX_FILE):
    root_chain(path)
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    try:
        a=os.fstat(fd)
        require(stat.S_ISREG(a.st_mode) and a.st_uid==0 and not a.st_mode&0o022
                and a.st_nlink==1 and 0<a.st_size<=limit,"UNTRUSTED_FILE")
        with os.fdopen(os.dup(fd),"rb") as stream:raw=stream.read(limit+1)
        b=os.fstat(fd);c=path.lstat()
        key=lambda s:(s.st_dev,s.st_ino,s.st_size,s.st_mtime_ns,s.st_ctime_ns,s.st_mode,s.st_uid,s.st_nlink)
        require(key(a)==key(b)==key(c) and len(raw)==a.st_size,"TRUST_FILE_CHANGED")
        return raw
    finally:os.close(fd)

def digest(raw):return hashlib.sha256(raw).hexdigest()

def object_at(path):
    raw=trusted_bytes(path,MAX_MANIFEST)
    return json.loads(raw,object_pairs_hook=unique),digest(raw)

def executable(spec,actual):
    require(type(spec) is dict and set(spec)=={"path","sha256"}
            and type(spec["path"]) is str and type(spec["sha256"]) is str
            and SHA.fullmatch(spec["sha256"]) is not None,"INVALID_RUNTIME_PIN")
    p=Path(spec["path"])
    require(p==actual and digest(trusted_bytes(p,128*1024*1024))==spec["sha256"],"RUNTIME_PIN_CHANGED")

def release_identity():
    require(os.geteuid()!=0 and os.getuid()==os.geteuid(),"UNPRIVILEGED_USER_REQUIRED")
    require(sys.flags.isolated and sys.dont_write_bytecode,"ISOLATED_PYTHON_REQUIRED")
    require(Path(__file__).absolute()==RELEASE/ENTRY,"INSTALLED_ENTRY_REQUIRED")
    root_chain(RELEASE/ENTRY)
    manifest,release_digest=object_at(POLICY)
    require(type(manifest) is dict and set(manifest)=={"format","generation","python","node","files"}
            and manifest["format"]=="post-apollo-tasks-release-v1"
            and type(manifest["generation"]) is int and 1<=manifest["generation"]<=1000000000
            and type(manifest["files"]) is dict and 1<=len(manifest["files"])<=256,"INVALID_RELEASE_PIN")
    executable(manifest["python"],Path("/proc/self/exe").resolve())
    executable(manifest["node"],Path("/usr/bin/node").resolve())
    actual={}
    for directory,dirs,names in os.walk(RELEASE,followlinks=False):
        folder=Path(directory)
        s=folder.lstat()
        require(folder.resolve()==folder and stat.S_ISDIR(s.st_mode) and s.st_uid==0 and not s.st_mode&0o022,"UNTRUSTED_RELEASE_DIRECTORY")
        for name in dirs:
            sub=folder/name
            require(not sub.is_symlink(),"RELEASE_LINK")
        for name in names:
            path=folder/name;relative=path.relative_to(RELEASE).as_posix()
            require(len(actual)<256 and relative in manifest["files"],"UNPINNED_RELEASE_FILE")
            actual[relative]=digest(trusted_bytes(path))
    require(actual==manifest["files"] and ENTRY in actual,"RELEASE_PIN_CHANGED")
    return manifest["generation"],release_digest

def activation_identity(generation,release_digest):
    path=Path("/etc/post-apollo")/("tasks-activation-"+str(os.geteuid())+".json")
    record,anchor=object_at(path)
    require(type(record) is dict and set(record)=={"format","uid","dataDir","generation","releaseDigest","sourceDigest","origin"}
            and record["format"]=="post-apollo-tasks-activation-v1"
            and type(record["uid"]) is int and record["uid"]==os.geteuid()
            and record["generation"]==generation and record["releaseDigest"]==release_digest
            and type(record["dataDir"]) is str and type(record["sourceDigest"]) is str
            and SHA.fullmatch(record["sourceDigest"]) is not None,"ACTIVATION_NOT_AUTHORIZED")
    return record,anchor

def main():
    require((len(sys.argv)==2 and sys.argv[1]=="--inspect")
            or (len(sys.argv)==3 and sys.argv[1] in ("--serve","--inspect-for"))
            or (len(sys.argv)==4 and sys.argv[1]=="--serve-for")
            or (len(sys.argv)==4 and sys.argv[1]=="--prepare-offline"),"EXPLICIT_ACTION_REQUIRED")
    generation,release_digest=release_identity()
    # Trusted system interpreter and node. No user PATH, NODE_OPTIONS,
    # Python module injection or mutable checkout dependency.
    os.environ.clear();os.environ["PATH"]="/usr/bin";os.umask(0o077)
    sys.path.insert(0,str(RELEASE/"services/projects"))
    if sys.argv[1]=="--prepare-offline":
        # Explicitly staged migration, never an implicit startup operation.
        # Activation must be separately reviewed and installed by admin.
        activation=Path("/etc/post-apollo")/("tasks-activation-"+str(os.geteuid())+".json")
        require(not activation.exists() and not activation.is_symlink(),"ALREADY_ACTIVATED")
        require(SHA.fullmatch(sys.argv[3]) is not None,"REVIEWED_SOURCE_DIGEST_REQUIRED")
        from task_records.production_prepare import prepare_offline
        result=prepare_offline(Path(sys.argv[2]),sys.argv[3],generation,release_digest)
        require(object_at(POLICY)[1]==release_digest and not activation.exists()
                and not activation.is_symlink(),"DEPLOYMENT_AUTHORITY_CHANGED")
        print(json.dumps(result,sort_keys=True),flush=True)
        return
    record,anchor=activation_identity(generation,release_digest)
    # Native consumer supplies its own data directory. A valid activation
    # for a different Quickshell data directory is never silently selected.
    if sys.argv[1] in ("--inspect-for","--serve-for"):
        supplied=Path(sys.argv[2])
        require(supplied.is_absolute() and ".." not in supplied.parts
                and supplied.resolve(strict=True)==Path(record["dataDir"]),
                "ACTIVATION_DATA_DIRECTORY_MISMATCH")
    from datetime import date
    from task_records.production_session import ProductionSession,inspect_session
    from task_records.transport import packet,serve
    def recheck():
        require(object_at(POLICY)[1]==release_digest,"RELEASE_REVOKED")
        now,actual=activation_identity(generation,release_digest)
        require(actual==anchor and now==record,"ACTIVATION_REVOKED")
    if sys.argv[1] in ("--inspect","--inspect-for"):
        print(json.dumps(inspect_session(record,recheck,anchor,include_preview=sys.argv[1]=="--inspect-for"),sort_keys=True),flush=True)
        return
    review=json.loads(sys.argv[-1],object_pairs_hook=unique)
    with ProductionSession(record,review,recheck,anchor) as owned:
        before=owned.baseline(owned.last["revision"],owned.last["digest"])
        day=date.today().isoformat()
        initial=packet(before["result"],owned.file,day)
        owned.baseline(owned.last["revision"],owned.last["digest"])
        serve(owned,initial,day)

if __name__=="__main__":
    try:main()
    except Exception:
        # Never expose task text, filesystem contents or private data paths.
        print("TASKS_PRODUCTION_HOST_REFUSED",file=sys.stderr)
        sys.exit(1)
