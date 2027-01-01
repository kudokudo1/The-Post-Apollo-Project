#!/usr/bin/python3
"""One deliberate Power pre-exit checkpoint; never performs a power action.

Return 0 only for exact Pretty Kitty native Save receipt; 10 when there is
no managed runtime (old/unmanaged terminal, unchanged Power behavior); 1
on any managed failure. No terminal inventory, paths, text or credentials
are output by this bridge.
"""
import os
from pathlib import Path
import re
import stat
import subprocess
import sys

OWNER = "post-apollo-pretty-kitty-checkpoint"

def private(node, kind):
    st=node.lstat()
    return st.st_uid==os.geteuid() and not st.st_mode&0o077 and kind(st.st_mode)

def checkpoint():
    runtime=os.environ.get("XDG_RUNTIME_DIR","")
    if not runtime.startswith("/") or runtime=="/":
        return 10
    root=Path(runtime)
    selected=root/OWNER
    try:
        selected.lstat()
    except FileNotFoundError:
        return 10
    except OSError:
        return 1
    try:
        if not private(root,stat.S_ISDIR) or not private(selected,stat.S_ISDIR):
            return 1
        if not private(selected/"kitty.sock",stat.S_ISSOCK):
            return 1
        # Exact opt-in owner installation; never discover other terminals,
        # arbitrary PATH commands or alternative IPC endpoints.
        helper=Path.home()/".local/bin/pretty-kitty-checkpoint"
        h=helper.lstat()
        if (not stat.S_ISREG(h.st_mode) or h.st_uid!=os.geteuid()
                or h.st_mode&0o022 or not h.st_mode&stat.S_IXUSR):
            return 1
        result=subprocess.run([str(helper),"save"],check=False,stdout=subprocess.PIPE,
                              stderr=subprocess.DEVNULL,timeout=16,shell=False)
        if result.returncode!=0 or not re.fullmatch(rb"KITTY CHECKPOINT SAVED // [1-9][0-9]* WINDOWS\n?",result.stdout):
            return 1
        return 0
    except (OSError,subprocess.SubprocessError,ValueError):
        return 1

if __name__=="__main__":
    sys.exit(checkpoint())
