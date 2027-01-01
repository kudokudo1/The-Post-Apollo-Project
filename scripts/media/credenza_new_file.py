"""Validate a Credenza new-file destination; pin and witness exact directory identity."""
from contextlib import contextmanager
from pathlib import Path
import os,re

class Refused(ValueError):pass

def witness(folder,expected):
    flags=os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC
    fd=os.open('/',flags)
    try:
        for part in folder.parts[1:]:
            child=os.open(part,flags,dir_fd=fd);os.close(fd);fd=child
        st=os.fstat(fd)
        if [str(st.st_dev),str(st.st_ino)]!=expected:raise Refused('SAVE DESTINATION CHANGED // CHOOSE AGAIN')
        return fd
    except BaseException:
        os.close(fd);raise

@contextmanager
def selected(value,extensions):
    if type(value) is not dict or set(value)!={'folder','parent','name'}:raise Refused('SAVE DESTINATION REQUIRED')
    folder,parent,name=(value[k] for k in ('folder','parent','name'))
    if not isinstance(folder,str) or not folder.startswith('/') or len(os.fsencode(folder))>4096 or any(ord(c)<32 or ord(c)==127 for c in folder) or (folder!='/' and any(x in ('','.','..') for x in folder[1:].split('/'))):raise Refused('INVALID SAVE FOLDER')
    if type(parent) is not list or len(parent)!=2 or not all(type(x) is str and re.fullmatch(r'[0-9]+',x) for x in parent):raise Refused('INVALID SAVE FOLDER IDENTITY')
    if not isinstance(name,str) or name!=name.strip() or name in ('','.','..') or len(os.fsencode(name))>255 or any(c in '/\\' or ord(c)<32 or ord(c)==127 for c in name) or Path(name).suffix.lower() not in extensions:raise Refused('INVALID NEW FILE NAME')
    folder=Path(folder)
    fd=witness(folder,parent)
    try:
        try:os.stat(name,dir_fd=fd,follow_symlinks=False)
        except FileNotFoundError:pass
        else:raise Refused('FILE EXISTS // CHOOSE NEW NAME')
        # Existing format-specific writers publish with exclusive hard links.
        # Their path resolves relative to this pinned descriptor, never a new
        # directory substituted at the user-selected spelling.
        path=Path('/proc/self/fd')/str(fd)/name
        yield path
        try:
            os.fsync(fd)
            current=witness(folder,parent);os.close(current)
        except (OSError,Refused) as exc:
            # A format owner may already have published into the pinned
            # original directory. Never suggest a blind retry or remove it.
            raise Refused("SAVE DESTINATION OR NEW FILE CHANGED // CHECK OUTPUT BEFORE RETRY") from exc
    finally:os.close(fd)
