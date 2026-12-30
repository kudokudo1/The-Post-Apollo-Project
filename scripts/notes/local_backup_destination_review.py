"""Read-only local destination review, not an enrollment, writer or lease."""
import os
from pathlib import Path
import re
import stat

LOCAL_FILESYSTEMS=frozenset(("ext2","ext3","ext4","btrfs","xfs","f2fs","zfs","vfat","exfat","ntfs3"))


class DestinationRejected(ValueError):
    pass


def selected_path(value):
    if (type(value) is not str or not value.startswith("/") or value=="/"
            or any(ord(char)<32 or char in '"\\' for char in value)):
        raise DestinationRejected("DESTINATION_INVALID")
    try:
        if len(value.encode("utf-16-le"))>4000 or str(Path(value))!=value:
            raise DestinationRejected("DESTINATION_INVALID")
    except UnicodeError:
        raise DestinationRejected("DESTINATION_INVALID") from None
    if any(part in (".","..") for part in value.split("/")):
        raise DestinationRejected("DESTINATION_INVALID")
    return Path(value)


def local_mount(fd):
    # Mount identity comes from the selected directory FD, not from guessing
    # a path prefix or treating a local-looking NFS/SMB mount as PC-local.
    with open(f"/proc/self/fdinfo/{fd}","r",encoding="ascii") as stream:
        ids=[line.split()[1] for line in stream if line.startswith("mnt_id:")]
    if len(ids)!=1 or re.fullmatch(r"[0-9]{1,20}",ids[0]) is None:
        raise DestinationRejected("DESTINATION_LOCALITY_UNCONFIRMED")
    with open("/proc/self/mountinfo","r",encoding="utf-8",errors="strict") as stream:
        for line in stream:
            before,sep,after=line.partition(" - ")
            if not sep: continue
            fields=before.split()
            if len(fields)<6 or fields[0]!=ids[0]: continue
            details=after.split()
            if len(details)<3 or details[0] not in LOCAL_FILESYSTEMS:
                raise DestinationRejected("DESTINATION_LOCALITY_UNCONFIRMED")
            if "rw" not in fields[5].split(",") or "rw" not in details[2].split(","):
                raise DestinationRejected("DESTINATION_NOT_WRITABLE")
            return ids[0],details[0]
    raise DestinationRejected("DESTINATION_LOCALITY_UNCONFIRMED")


def review_directory(owner_root, value, snapshot_bytes):
    path=selected_path(value)
    try:
        if path.resolve(strict=True)!=path:
            raise DestinationRejected("DESTINATION_CANONICAL_REQUIRED")
        if path==owner_root or path in owner_root.parents or owner_root in path.parents:
            raise DestinationRejected("DESTINATION_NOT_INDEPENDENT")
        fd=os.open(path,os.O_RDONLY|os.O_DIRECTORY|os.O_NOFOLLOW|os.O_CLOEXEC)
    except DestinationRejected:
        raise
    except (OSError,ValueError,RuntimeError):
        raise DestinationRejected("DESTINATION_UNAVAILABLE") from None
    try:
        info=os.fstat(fd)
        if not stat.S_ISDIR(info.st_mode) or info.st_uid!=os.getuid() or info.st_mode&0o077:
            raise DestinationRejected("DESTINATION_PRIVATE_REQUIRED")
        if not os.access(path,os.R_OK|os.W_OK|os.X_OK,effective_ids=True):
            raise DestinationRejected("DESTINATION_NOT_WRITABLE")
        mount_id,filesystem=local_mount(fd)
        capacity=os.fstatvfs(fd)
        if capacity.f_flag&os.ST_RDONLY:
            raise DestinationRejected("DESTINATION_NOT_WRITABLE")
        if capacity.f_bavail*capacity.f_frsize<snapshot_bytes:
            raise DestinationRejected("DESTINATION_SPACE_INSUFFICIENT")
        # Recheck exact visible destination identity before reporting; no
        # listing, probe-write, creation or deletion of any destination files.
        end=os.stat(path,follow_symlinks=False)
        if path.resolve(strict=True)!=path or (end.st_dev,end.st_ino,end.st_uid,end.st_mode)!=(info.st_dev,info.st_ino,info.st_uid,info.st_mode):
            raise DestinationRejected("DESTINATION_CHANGED")
        return {"path":str(path),"directoryIdentity":{"device":str(info.st_dev),
            "inode":str(info.st_ino),"mountId":mount_id,"filesystem":filesystem}}
    except DestinationRejected:
        raise
    except (OSError,ValueError,RuntimeError):
        raise DestinationRejected("DESTINATION_UNAVAILABLE") from None
    finally:
        os.close(fd)
