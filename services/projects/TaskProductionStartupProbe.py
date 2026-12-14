#!/usr/bin/env python3
"""Cooperative TASKS startup route observation; never opens task records.

A positive legacy result requires both activation and migrated layout absent.
Any unknown or partial state is closed. This is not write authority or an
OS-wide freeze. The operator must keep the old shell closed during migration.
"""
import json
import os
from pathlib import Path
import stat
import sys

ADMIN=Path("/etc/post-apollo")

def absent_or_stat(path):
    try:return path.lstat()
    except FileNotFoundError:return None

def directory_chain(path,*,trusted=False):
    """Do not treat links, permissions errors or non-directories as absence."""
    if not path.is_absolute() or str(path).startswith("//") or ".." in path.parts:
        raise ValueError("INVALID_DIRECTORY")
    for p in (*reversed(path.parents),path):
        s=absent_or_stat(p)
        if s is None:return False
        if not stat.S_ISDIR(s.st_mode):
            raise ValueError("INVALID_DIRECTORY")
        if trusted and (s.st_uid!=0 or s.st_mode&0o022):
            raise ValueError("UNTRUSTED_DIRECTORY")
    return True

def select(data,uid,admin=ADMIN):
    if type(uid) is not int or uid<0:
        raise ValueError("INVALID_USER")
    if not data.is_absolute() or data==Path("/") or str(data).startswith("//") or ".." in data.parts:
        raise ValueError("INVALID_DATA_DIRECTORY")
    # A malformed activation path still counts as evidence of a transition;
    # never enable JSON because the production host would refuse it.
    admin_exists=directory_chain(admin,trusted=True)
    activation=absent_or_stat(admin/("tasks-activation-"+str(uid)+".json")) if admin_exists else None
    # Fedora Silverblue commonly exposes /home as a symlink to /var/home.
    # Resolve the user data location, not the administrator trust chain.
    data=data.resolve(strict=False)
    if data==Path("/"):raise ValueError("INVALID_DATA_DIRECTORY")
    data_exists=directory_chain(data)
    layout=absent_or_stat(data/"tasks-sqlite-v1") if data_exists else None
    # Root may observe a clean legacy directory (including existing native
    # CI fixtures), but is never permitted to select production SQLite.
    if uid==0:
        return "LEGACY" if activation is None and layout is None else "BLOCKED"
    if activation is not None:
        if not (stat.S_ISREG(activation.st_mode) and activation.st_uid==0
                and not activation.st_mode&0o022 and activation.st_nlink==1):
            return "BLOCKED"
        return "SQLITE" if layout is not None and stat.S_ISDIR(layout.st_mode) else "BLOCKED"
    return "BLOCKED" if layout is not None else "LEGACY"

def main():
    if not sys.flags.isolated or not sys.dont_write_bytecode or os.getuid()!=os.geteuid():
        raise ValueError("ISOLATED_USER_REQUIRED")
    if len(sys.argv)!=2 or not sys.argv[1] or any(ord(c)<32 for c in sys.argv[1]):
        raise ValueError("EXPLICIT_DATA_DIRECTORY_REQUIRED")
    data=Path(sys.argv[1])
    if str(data)!=sys.argv[1]:
        raise ValueError("NONCANONICAL_DATA_DIRECTORY")
    print(json.dumps({"format":1,"route":select(data,os.geteuid())},separators=(",",":")),flush=True)

if __name__=="__main__":
    try:main()
    except Exception:
        print("TASKS_STARTUP_PROBE_REFUSED",file=sys.stderr)
        sys.exit(1)
