#!/usr/bin/env python3
"""Initial TASKS release packaging and administrator-reviewed installation.

No source data, automatic privilege escalation, update, replacement or
removal. Activation publication is an independent administrator action. Execute the administrator installer only from an
independently reviewed, administrator-controlled copy of this script.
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
ROOT=Path(__file__).resolve().parents[2]
ENTRY="services/projects/TaskProductionHost.py"
SHA=re.compile(r"[0-9a-f]{64}")
MAX_FILE=16*1024*1024
FILES=(
    ENTRY,
    "services/projects/ExperimentalTaskSqliteRecordsV2.py",
    "services/projects/ExperimentalTaskSqliteStore.py",
    "services/hub/ApolloHubTodoPolicy.js",
    "services/projects/UnifiedProjectModelV2.js",
    "widgets/tasks/TaskTodayPolicy.js",
    "widgets/tasks/TaskPlannerPolicy.js",
)+tuple("services/projects/task_records/"+name for name in (
    "__init__.py","TaskBucketsR3b2.cjs","TaskHierarchyHistoryR3i4.py",
    "TaskHierarchyMigrationR3c1.cjs","TaskHierarchySqliteR3c2.py",
    "TaskHierarchyTransactionsR3c2b.py","TaskLifecycleSqliteR3c2c.py",
    "TaskNotesImportR3l6.py","TaskProjectDirectHostR3i.py","TaskProjectLifecycleR3l5.py",
    "TaskSharedAdmissionR3l3.py","TaskSharedRecoveryR3l8.py","clock.py","custody.py",
    "hierarchy_r3c3_migration_oracle.cjs","migration.py","notes_import_r3l6.cjs",
    "observation.py","owner_authority.py","production_session.py","projection.py",
    "shared_projection_r3l1.cjs","transport.py","production_prepare.py"))

def require(ok,reason):
    if not ok:raise RuntimeError(reason)
def digest(raw):return hashlib.sha256(raw).hexdigest()
def wire(value):return json.dumps(value,sort_keys=True,separators=(",",":"),allow_nan=False).encode("utf-8")
def unique(pairs):
    value={}
    for k,v in pairs:
        require(k not in value,"DUPLICATE_KEY");value[k]=v
    return value

def capture(path,limit=MAX_FILE):
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    try:
        a=os.fstat(fd)
        require(stat.S_ISREG(a.st_mode) and 0<a.st_size<=limit,"INVALID_RELEASE_FILE")
        with os.fdopen(os.dup(fd),"rb") as f:raw=f.read(limit+1)
        b=os.fstat(fd)
        key=lambda s:(s.st_dev,s.st_ino,s.st_size,s.st_mtime_ns,s.st_ctime_ns)
        require(key(a)==key(b)==key(path.lstat()) and len(raw)==a.st_size,"RELEASE_FILE_CHANGED")
        return raw
    finally:os.close(fd)

def sync_dir(path):
    fd=os.open(path,os.O_RDONLY|os.O_DIRECTORY)
    try:os.fsync(fd)
    finally:os.close(fd)

def create_file(path,raw,mode):
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,mode)
    try:
        with os.fdopen(os.dup(fd),"wb") as f:f.write(raw);f.flush();os.fsync(f.fileno())
    finally:os.close(fd)
    sync_dir(path.parent)
    require(capture(path,max(MAX_FILE,len(raw)))==raw,"RELEASE_READBACK_FAILED")

def runtime_pin(path):
    actual=path.resolve(strict=True)
    return {"path":str(actual),"sha256":digest(capture(actual,128*1024*1024))}

def runtime_pins():
    return runtime_pin(Path("/usr/bin/python3")),runtime_pin(Path("/usr/bin/node"))

def bundle(destination,generation):
    require(destination.is_absolute() and destination.parent.resolve()==destination.parent
            and not destination.exists() and not destination.is_symlink(),"EXCLUSIVE_BUNDLE_REQUIRED")
    require(type(generation) is int and 1<=generation<=1000000000,"INVALID_GENERATION")
    python,node=runtime_pins()
    captured={relative:capture(ROOT/relative) for relative in FILES}
    manifest={"format":"post-apollo-tasks-release-v1","generation":generation,
              "python":python,"node":node,"files":{k:digest(v) for k,v in captured.items()}}
    raw=wire(manifest)
    destination.mkdir(mode=0o700)
    sync_dir(destination.parent)
    for relative,body in captured.items():
        target=destination/"release"/relative
        target.parent.mkdir(parents=True,exist_ok=True)
        create_file(target,body,0o600)
    create_file(destination/"release.json",raw,0o600)
    return {"generation":generation,"releaseDigest":digest(raw),"files":len(captured),
            "installed":False,"activated":False}

def secure_root_directory(path):
    require(path.is_absolute() and path.resolve()==path,"UNTRUSTED_INSTALL_PATH")
    for parent in (*reversed(path.parents),path):
        s=parent.lstat()
        require(stat.S_ISDIR(s.st_mode) and s.st_uid==0 and not s.st_mode&0o022,"UNTRUSTED_INSTALL_PARENT")

def install(source,expected):
    require(os.geteuid()==0 and os.getuid()==0,"ADMINISTRATOR_REQUIRED")
    require(type(expected) is str and SHA.fullmatch(expected) is not None,"REVIEWED_DIGEST_REQUIRED")
    require(source.is_absolute() and source.resolve()==source,"EXPLICIT_BUNDLE_REQUIRED")
    raw=capture(source/"release.json",1024*1024)
    require(digest(raw)==expected,"UNREVIEWED_RELEASE")
    m=json.loads(raw,object_pairs_hook=unique)
    require(type(m) is dict and set(m)=={"format","generation","python","node","files"}
            and m["format"]=="post-apollo-tasks-release-v1" and type(m["generation"]) is int
            and 1<=m["generation"]<=1000000000 and type(m["files"]) is dict
            and set(m["files"])==set(FILES),"INVALID_RELEASE_MANIFEST")
    python,node=runtime_pins()
    require(m["python"]==python and m["node"]==node,"RUNTIME_PIN_CHANGED")
    # Capture reviewed bytes before touching a privileged destination.
    captured={relative:capture(source/"release"/relative) for relative in FILES}
    require({k:digest(v) for k,v in captured.items()}==m["files"],"BUNDLE_CHANGED")
    require(not RELEASE.exists() and not RELEASE.is_symlink()
            and not POLICY.exists() and not POLICY.is_symlink(),"EXISTING_INSTALL_REFUSED")
    for directory in (RELEASE.parent,POLICY.parent):
        secure_root_directory(directory.parent)
        if not directory.exists() and not directory.is_symlink():
            directory.mkdir(mode=0o755);sync_dir(directory.parent)
        secure_root_directory(directory)
    # An existing activation is never inherited by a new initial install.
    require(not any(POLICY.parent.glob("tasks-activation-*.json")),"EXISTING_ACTIVATION_REFUSED")
    RELEASE.mkdir(mode=0o755);sync_dir(RELEASE.parent)
    for relative,body in captured.items():
        target=RELEASE/relative
        target.parent.mkdir(parents=True,exist_ok=True)
        secure_root_directory(target.parent)
        create_file(target,body,0o644)
    # Publish the independent pin only after every installed byte is checked.
    for folder,dirs,names in os.walk(RELEASE,topdown=False):sync_dir(Path(folder))
    require({k:digest(capture(RELEASE/k)) for k in FILES}==m["files"],"INSTALLED_READBACK_FAILED")
    create_file(POLICY,raw,0o644)
    return {"generation":m["generation"],"releaseDigest":expected,"files":len(captured),
            "installed":True,"activated":False}

def activate_initial(source,expected):
    """Publish exact separately reviewed proposal; never inspect user data as root.

    This is only the administrative authorization boundary. The unprivileged
    host independently validates the frozen source, migration and reviewed
    working database before allowing a session. No writer is launched here.
    """
    require(os.geteuid()==0 and os.getuid()==0,"ADMINISTRATOR_REQUIRED")
    require(type(expected) is str and SHA.fullmatch(expected) is not None,"REVIEWED_DIGEST_REQUIRED")
    require(source.is_absolute(),"EXPLICIT_PROPOSAL_REQUIRED")
    secure_root_directory(source.parent)
    meta=source.lstat()
    require(stat.S_ISREG(meta.st_mode) and meta.st_uid==0 and not meta.st_mode&0o022
            and meta.st_nlink==1,"UNTRUSTED_PROPOSAL")
    raw=capture(source,1024*1024)
    require(digest(raw)==expected,"UNREVIEWED_ACTIVATION")
    record=json.loads(raw,object_pairs_hook=unique)
    require(type(record) is dict and set(record)=={"format","uid","dataDir","generation","releaseDigest","sourceDigest","origin"}
            and record["format"]=="post-apollo-tasks-activation-v1"
            and type(record["uid"]) is int and 0<record["uid"]<4294967295
            and type(record["generation"]) is int and 1<=record["generation"]<=1000000000
            and all(type(record[k]) is str and SHA.fullmatch(record[k]) is not None
                    for k in ("releaseDigest","sourceDigest")),"INVALID_ACTIVATION_PROPOSAL")
    data=record["dataDir"]
    require(type(data) is str and data.startswith("/") and not data.startswith("//")
            and len(data)<=4096 and not any(ord(c)<32 or ord(c)==127 for c in data)
            and str(Path(data))==data and ".." not in Path(data).parts and data!="/",
            "INVALID_DATA_DIRECTORY")
    origin=record["origin"]
    require(type(origin) is dict and set(origin)=={"revision","digest","historyDigest"}
            and type(origin["revision"]) is int and origin["revision"]==0
            and all(type(origin[k]) is str and SHA.fullmatch(origin[k]) is not None
                    for k in ("digest","historyDigest")),"INVALID_MIGRATION_ORIGIN")
    secure_root_directory(POLICY.parent)
    secure_root_directory(RELEASE)
    def pinned(path,limit=MAX_FILE):
        secure_root_directory(path.parent)
        s=path.lstat()
        require(stat.S_ISREG(s.st_mode) and s.st_uid==0 and not s.st_mode&0o022
                and s.st_nlink==1,"UNTRUSTED_INSTALLED_FILE")
        return capture(path,limit)
    manifest_raw=pinned(POLICY,1024*1024)
    require(digest(manifest_raw)==record["releaseDigest"],"ACTIVATION_RELEASE_CHANGED")
    m=json.loads(manifest_raw,object_pairs_hook=unique)
    require(type(m) is dict and set(m)=={"format","generation","python","node","files"}
            and m["format"]=="post-apollo-tasks-release-v1" and m["generation"]==record["generation"]
            and type(m["files"]) is dict and set(m["files"])==set(FILES),"INVALID_RELEASE_MANIFEST")
    python,node=runtime_pins()
    require(m["python"]==python and m["node"]==node,"RUNTIME_PIN_CHANGED")
    actual={}
    for folder,dirs,names in os.walk(RELEASE,followlinks=False):
        parent=Path(folder)
        secure_root_directory(parent)
        for name in dirs:secure_root_directory(parent/name)
        for name in names:
            file=parent/name;relative=file.relative_to(RELEASE).as_posix()
            require(relative in m["files"],"UNPINNED_RELEASE_FILE")
            actual[relative]=digest(pinned(file))
    require(actual==m["files"],"INSTALLED_RELEASE_CHANGED")
    target=POLICY.parent/("tasks-activation-"+str(record["uid"])+".json")
    require(not target.exists() and not target.is_symlink(),"EXISTING_ACTIVATION_REFUSED")
    # Only root-owned files are created. Exclusive publication never replaces
    # an existing record. A partial publication fails closed at the host.
    create_file(target,raw,0o644)
    return {"activationDigest":expected,"releaseDigest":record["releaseDigest"],
            "uid":record["uid"],"activationPublished":True,
            "writerStarted":False,"startupSelected":False}

def main():
    require(sys.flags.isolated and sys.dont_write_bytecode,"ISOLATED_PYTHON_REQUIRED")
    require(len(sys.argv)==4 and sys.argv[1] in ("--bundle","--install","--activate-initial"),"EXPLICIT_ACTION_REQUIRED")
    os.umask(0o022 if sys.argv[1] in ("--install","--activate-initial") else 0o077)
    if sys.argv[1]=="--bundle":result=bundle(Path(sys.argv[2]),int(sys.argv[3]))
    elif sys.argv[1]=="--install":result=install(Path(sys.argv[2]),sys.argv[3])
    else:result=activate_initial(Path(sys.argv[2]),sys.argv[3])
    print(json.dumps(result,sort_keys=True),flush=True)

if __name__=="__main__":
    try:main()
    except Exception:
        print("TASKS_RELEASE_DEPLOYMENT_REFUSED",file=sys.stderr);sys.exit(1)
