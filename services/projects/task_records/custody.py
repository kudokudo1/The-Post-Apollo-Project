"""Private file custody helpers, retaining the explicit disposable guard."""
import os
from pathlib import Path
import stat
from .TaskHierarchySqliteR3c2 import check,m10l
LIMIT=1048576

def read_bytes(path,limit=LIMIT):
    fd=os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK)
    try:
        a=os.fstat(fd)
        check(stat.S_ISREG(a.st_mode) and a.st_uid==os.geteuid() and not stat.S_IMODE(a.st_mode)&0o077 and a.st_nlink==1,"UNSAFE_FIXTURE")
        with os.fdopen(os.dup(fd),"rb") as f:raw=f.read(limit+1)
        b=os.fstat(fd)
        check(len(raw)<=limit and (a.st_size,a.st_mtime_ns,a.st_ctime_ns)==(b.st_size,b.st_mtime_ns,b.st_ctime_ns),"SOURCE_CHANGED_OR_LIMIT")
        return raw
    finally:os.close(fd)

def write_new(path,raw):
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
    try:
        with os.fdopen(os.dup(fd),"wb") as f:
            f.write(raw);f.flush();os.fsync(f.fileno())
    finally:os.close(fd)
    directory=os.open(path.parent,os.O_RDONLY|os.O_DIRECTORY)
    try:os.fsync(directory)
    finally:os.close(directory)
    check(read_bytes(path,max(LIMIT,len(raw)))==raw,"FILE_READBACK_FAILED")

MARKER=b"R3L3_SYNTHETIC_ONLY\n"

def guard(root):
    check(isinstance(root,Path) and root.is_absolute()
          and root.parent==root.parent.resolve() and root.name.startswith("tasks-r3l3-"),"FIXTURE_ONLY")
    m10l._validator._owned_private_directory(root)
    check(read_bytes(root/"R3L3_TEST_ONLY")==MARKER,"FIXTURE_ONLY")

