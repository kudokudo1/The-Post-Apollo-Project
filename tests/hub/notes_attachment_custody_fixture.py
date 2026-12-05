"""R1d1 disposable attachment custody rehearsal, not a live service.

No CLI, no production root, no document mutation, no automatic deletion.
Uses the existing Notes authority admission and tests publish-before-reference.
Byte custody does not establish that content is safe to render.
"""
import hashlib
import importlib.util
import os
from pathlib import Path
import re
import secrets
import stat
from contextlib import contextmanager

spec = importlib.util.spec_from_file_location(
    "notes_authority", Path(__file__).resolve().parents[2] / "scripts/notes/json_writer_authority.py")
authority = importlib.util.module_from_spec(spec)
spec.loader.exec_module(authority)

MARKER = "R1D1 disposable synthetic attachment fixture\n"
MAX_BYTES = 256 * 1024
MAX_ASSETS = 64
MAX_TOTAL = 4 * 1024 * 1024
REF = re.compile(r"asset:([0-9a-f]{64})\.(png|svg)")
NAME = re.compile(r"[0-9a-f]{64}\.(png|svg)")
TEMP = re.compile(r"\.stage-[0-9a-f]{32}")
class Refused(ValueError):
    pass

def fixture_root(root):
    if not isinstance(root, Path) or not root.is_absolute() or root.parent != Path("/tmp") or not root.name.startswith("pa-notes-r1d1-"):
        raise Refused("FIXTURE_ONLY")
    if root.resolve(strict=True) != root:
        raise Refused("UNSAFE_ROOT")
    st = root.lstat()
    if not stat.S_ISDIR(st.st_mode) or st.st_uid != os.getuid() or st.st_mode & 0o077:
        raise Refused("UNSAFE_ROOT")
    if authority.read_file(root / "fixture.marker", 128, private=True) != MARKER.encode():
        raise Refused("FIXTURE_ONLY")

@contextmanager
def admitted(root):
    fixture_root(root)
    with authority.ownership(root):
        assets = root / "assets"
        assets.mkdir(mode=0o700, exist_ok=True)
        fd = os.open(assets, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
        try:
            st = os.fstat(fd)
            if st.st_uid != os.getuid() or st.st_mode & 0o077:
                raise Refused("UNSAFE_ASSETS")
            authority.migration.sync_dir(root)
            yield fd
        finally:
            os.close(fd)

def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def read_at(fd, name):
    try:
        file = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd)
    except FileNotFoundError:
        return None
    with os.fdopen(file, "rb") as stream:
        before = os.fstat(stream.fileno())
        if (not stat.S_ISREG(before.st_mode) or before.st_uid != os.getuid()
                or before.st_mode & 0o077 or before.st_nlink != 1 or before.st_size > MAX_BYTES):
            raise Refused("UNSAFE_ASSET")
        raw = stream.read(MAX_BYTES + 1)
        after = os.fstat(stream.fileno())
        if len(raw) != before.st_size or len(raw) > MAX_BYTES or (
                before.st_mtime_ns, before.st_ctime_ns, before.st_size) != (
                after.st_mtime_ns, after.st_ctime_ns, after.st_size):
            raise Refused("ASSET_CHANGED")
        return raw

def inventory(fd):
    names = os.listdir(fd)
    if len(names) > MAX_ASSETS * 2:
        raise Refused("INVENTORY_LIMIT")
    items, stages = {}, []
    for name in names:
        if TEMP.fullmatch(name):
            stages.append(name)
        elif NAME.fullmatch(name):
            raw = read_at(fd, name)
            if raw is None or digest(raw) != name.split(".")[0]:
                raise Refused("ASSET_INTEGRITY")
            items[name] = len(raw)
        else:
            raise Refused("UNKNOWN_ENTRY")
    if len(items) > MAX_ASSETS or sum(items.values()) > MAX_TOTAL:
        raise Refused("INVENTORY_LIMIT")
    return items, stages

def put(root, kind, raw, checkpoint=None):
    if kind not in ("png", "svg") or type(raw) is not bytes or not 0 < len(raw) <= MAX_BYTES:
        raise Refused("ASSET_INPUT")
    name = digest(raw) + "." + kind
    with admitted(root) as fd:
        items, stages = inventory(fd)
        if stages:
            raise Refused("RECOVERY_REQUIRED")
        if name in items:
            if read_at(fd, name) != raw:
                raise Refused("ASSET_INTEGRITY")
            return "asset:" + name
        if len(items) >= MAX_ASSETS or sum(items.values()) + len(raw) > MAX_TOTAL:
            raise Refused("CAPACITY")
        stage = ".stage-" + secrets.token_hex(16)
        temp = os.open(stage, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=fd)
        # Intentionally retain staging files on exceptions for explicit recovery.
        with os.fdopen(temp, "wb") as stream:
            stream.write(raw)
            stream.flush()
            os.fsync(stream.fileno())
        os.fsync(fd)
        if checkpoint:
            checkpoint("staged")
        # Exclusive publication, no overwrite. Link/unlink creates a brief
        # two-link interval; recovery verifies both names before cleanup.
        os.link(stage, name, src_dir_fd=fd, dst_dir_fd=fd, follow_symlinks=False)
        os.fsync(fd)
        if checkpoint:
            checkpoint("published")
        os.unlink(stage, dir_fd=fd)
        os.fsync(fd)
        if read_at(fd, name) != raw:
            raise OSError("asset readback mismatch")
        return "asset:" + name

def resolve(root, ref):
    match = REF.fullmatch(ref) if type(ref) is str else None
    if not match:
        raise Refused("INVALID_REF")
    with admitted(root) as fd:
        name = match[1] + "." + match[2]
        raw = read_at(fd, name)
        if raw is None:
            raise Refused("MISSING_ASSET")
        if digest(raw) != match[1]:
            raise Refused("ASSET_INTEGRITY")
        return raw

def recover_staging(root):
    """Explicit fixture recovery. Never remove published assets."""
    with admitted(root) as fd:
        names = os.listdir(fd)
        if len(names) > MAX_ASSETS * 2 or any(not (NAME.fullmatch(n) or TEMP.fullmatch(n)) for n in names):
            raise Refused("UNKNOWN_ENTRY")
        stages = [n for n in names if TEMP.fullmatch(n)]
        # Validate all staging links before changing anything. A published
        # hard-link pair must be exactly one stage and one verified asset.
        for stage in stages:
            f = os.open(stage, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=fd)
            with os.fdopen(f, "rb") as stream:
                st = os.fstat(stream.fileno())
                if not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid() or st.st_mode & 0o077 or st.st_size > MAX_BYTES or st.st_nlink not in (1,2):
                    raise Refused("UNSAFE_STAGE")
                raw = stream.read(MAX_BYTES+1)
                if len(raw) != st.st_size:
                    raise Refused("STAGE_CHANGED")
                if st.st_nlink == 2:
                    matches = []
                    for name in names:
                        if NAME.fullmatch(name):
                            target = os.stat(name, dir_fd=fd, follow_symlinks=False)
                            if (target.st_dev,target.st_ino)==(st.st_dev,st.st_ino):
                                matches.append(name)
                    if len(matches)!=1 or matches[0].split(".")[0]!=digest(raw):
                        raise Refused("UNSAFE_STAGE_LINK")
        for stage in stages:
            os.unlink(stage, dir_fd=fd)
        os.fsync(fd)
        items, remaining = inventory(fd)
        return {"stagingRemoved":len(stages),"published":len(items)}

def inspect_references(root, refs):
    """Caller supplies a complete synthetic reference set. Never garbage collect."""
    if type(refs) is not list or len(refs)>MAX_ASSETS*4 or any(type(r) is not str or not REF.fullmatch(r) for r in refs):
        raise Refused("INVALID_REF_SET")
    with admitted(root) as fd:
        items, stages = inventory(fd)
        wanted = {r[6:] for r in refs}
        return {"missing":sorted(wanted-set(items)), "unreferenced":sorted(set(items)-wanted), "staging":len(stages)}
