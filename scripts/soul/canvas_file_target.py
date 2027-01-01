"""Local same-file Save authority: exact path and content receipt, no archive-derived paths."""
import hashlib
import os
from pathlib import Path
import secrets
import stat
import ctypes
from decimal import Decimal, InvalidOperation

LIMIT = 128 * 1024 * 1024
FORMATS = {'.png':'png','.jpg':'jpeg','.jpeg':'jpeg','.webp':'webp','.svg':'svg','.gif':'gif','.tiff':'tiff','.tif':'tiff'}

class Invalid(ValueError):
    pass


def need(ok, reason):
    if not ok: raise Invalid(reason)


def canonical(path):
    p=Path(path)
    need(p.is_absolute() and p.name not in ('','.', '..') and not any(ord(c)<32 for c in str(p)), 'FILE_TARGET_INVALID')
    return p.parent.resolve(strict=True)/p.name


def read_file(parent, name):
    fd=os.open(name, os.O_RDONLY|os.O_NOFOLLOW|os.O_CLOEXEC|os.O_NONBLOCK,dir_fd=parent)
    with os.fdopen(fd,'rb') as f:
        first=os.fstat(f.fileno())
        need(stat.S_ISREG(first.st_mode) and first.st_uid==os.getuid() and first.st_nlink==1 and 0<first.st_size<=LIMIT,'FILE_TARGET_UNSAFE')
        data=f.read(LIMIT+1);last=os.fstat(f.fileno())
        key=lambda x:(x.st_dev,x.st_ino,x.st_size,x.st_mtime_ns,x.st_ctime_ns)
        need(key(first)==key(last) and len(data)==first.st_size,'FILE_TARGET_CHANGED')
    return first,data


def receipt(parent,path,background):
    info,data=read_file(parent,path.name); d=os.fstat(parent)
    fmt=FORMATS.get(path.suffix.lower());need(fmt is not None and background in ('paper','alpha','guide'),'FILE_TARGET_FORMAT')
    return {'path':str(path),'format':fmt,'background':background,'parent':[str(d.st_dev),str(d.st_ino)],
            'file':[str(info.st_dev),str(info.st_ino),str(info.st_size),str(info.st_mtime_ns)],'sha256':hashlib.sha256(data).hexdigest()}


def observe(path,background='alpha'):
    p=canonical(path);parent=os.open(p.parent,os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC)
    try:return receipt(parent,p,background)
    finally:os.close(parent)


def exchange(parent,a,b):
    # Linux atomic rename exchange preserves the displaced inode until verified.
    libc=ctypes.CDLL(None,use_errno=True)
    fn=getattr(libc,'renameat2',None);need(fn is not None,'FILE_TARGET_ATOMIC_REPLACE_UNAVAILABLE')
    fn.argtypes=[ctypes.c_int,ctypes.c_char_p,ctypes.c_int,ctypes.c_char_p,ctypes.c_uint]
    if fn(parent,os.fsencode(a),parent,os.fsencode(b),2):raise OSError(ctypes.get_errno(),'atomic replace failed')


def replace(expected,writer):
    need(type(expected) is dict and set(expected)=={'path','format','background','parent','file','sha256'},'FILE_TARGET_INVALID')
    p=canonical(expected['path']);need(str(p)==expected['path'],'FILE_TARGET_CHANGED')
    parent=os.open(p.parent,os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC)
    temp='.soul-save-'+secrets.token_hex(12); created=False; swapped=False; preserve=False
    try:
        need(receipt(parent,p,expected['background'])==expected,'FILE_TARGET_CHANGED // USE SAVE AS')
        old_mode=os.stat(p.name,dir_fd=parent,follow_symlinks=False).st_mode
        fd=os.open(temp,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600,dir_fd=parent);created=True
        with os.fdopen(fd,'wb') as f:writer(f);f.flush();os.fchmod(f.fileno(),stat.S_IMODE(old_mode)&0o666);os.fsync(f.fileno())
        staged=os.stat(temp,dir_fd=parent,follow_symlinks=False)
        need(0<staged.st_size<=LIMIT,'FILE_TARGET_OUTPUT_LIMIT')
        need(receipt(parent,p,expected['background'])==expected,'FILE_TARGET_CHANGED // USE SAVE AS')
        exchange(parent,temp,p.name);swapped=True
        # Check the actual displaced inode/bytes (not merely a preceding stat).
        old,raw=read_file(parent,temp)
        actual=[str(old.st_dev),str(old.st_ino),str(old.st_size),str(old.st_mtime_ns)]
        if actual!=expected['file'] or hashlib.sha256(raw).hexdigest()!=expected['sha256']:
            current=os.stat(p.name,dir_fd=parent,follow_symlinks=False)
            if (current.st_dev,current.st_ino)==(staged.st_dev,staged.st_ino):
                exchange(parent,temp,p.name);swapped=False
            else:preserve=True
            raise Invalid('FILE_TARGET_CHANGED // DISPLACED FILE RETAINED' if preserve else 'FILE_TARGET_CHANGED // USE SAVE AS')
        result=receipt(parent,p,expected['background'])
        need(result['file'][:2]==[str(staged.st_dev),str(staged.st_ino)],'FILE_TARGET_CHANGED // CHECK FILE')
        os.fsync(parent)
        return result
    except Exception:
        # An uncertain exchange retains the displaced file for explicit recovery.
        if swapped:preserve=True
        raise
    finally:
        if created and not preserve:os.unlink(temp,dir_fd=parent)
        os.close(parent)


def read_selected(path,identity,size,modified,change):
    p=canonical(path);parent=os.open(p.parent,os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC)
    try:
        info,raw=read_file(parent,p.name)
        need(type(identity) is list and identity==[str(info.st_dev),str(info.st_ino)] and type(size) is int and size==info.st_size,'SHELF_FILE_CHANGED')
        try:
            need(int(Decimal(modified)*1000000000)==info.st_mtime_ns and int(Decimal(change)*1000000000)==info.st_ctime_ns,'SHELF_FILE_CHANGED')
        except (InvalidOperation,ValueError,TypeError):raise Invalid('SHELF_FILE_CHANGED') from None
        fmt=FORMATS.get(p.suffix.lower());need(fmt is not None,'FILE_TARGET_FORMAT')
        d=os.fstat(parent);background='paper' if fmt in ('jpeg','gif') else 'alpha'
        result={'path':str(p),'format':fmt,'background':background,'parent':[str(d.st_dev),str(d.st_ino)],'file':[str(info.st_dev),str(info.st_ino),str(info.st_size),str(info.st_mtime_ns)],'sha256':hashlib.sha256(raw).hexdigest()}
        return raw,result
    finally:os.close(parent)
