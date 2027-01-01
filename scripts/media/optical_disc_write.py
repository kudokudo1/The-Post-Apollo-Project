"""One explicit PX-9 virtual Data CD-R WAV copy, backend proof only.

Not an optical burner, recorder, service, or file browser. The existing optical
owner must supply its private storage directory, exact selected Shelf file,
unique blank instance and synchronous current-blank witness. The caller must
serialize seat/eject and commit. No production caller is connected yet.
"""
from dataclasses import dataclass
import hashlib
import os
from pathlib import Path
import re
import stat
import sys
import uuid

from virtual_usb_storage import directory, private_directory, CHUNK, MAX_BYTES
from credenza_media_source import clean, fingerprint

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "audio"))
from hifi_cd_wav_profile import verify_pcm

TOKEN = re.compile(r"[a-f0-9]{32}")
IDENTITY = re.compile(r"[0-9]+(?::[0-9]+){4}")

@dataclass(frozen=True)
class Blank:
    instance: str
    stock_id: str = "stock:data-cdr"

@dataclass(frozen=True)
class Selection:
    path: str
    folder: str
    identity: str

@dataclass(frozen=True)
class WrittenDisc:
    blank: Blank
    uri: str
    file_identity: str
    source_identity: str
    sha256: str
    bytes: int
    codec: str = "pcm_s16le"
    format: str = "wav"
    kind: str = "px9-data-cdr-written"


def _filename(blank):
    if (not isinstance(blank, Blank) or blank.stock_id != "stock:data-cdr"
            or not TOKEN.fullmatch(blank.instance)):
        raise ValueError("EXACT DATA CD-R BLANK REQUIRED")
    return blank.instance + ".data-cdr.wav"


def _file(fd):
    info = os.fstat(fd)
    if (not stat.S_ISREG(info.st_mode) or info.st_mode & 0o111
            or not 44 < info.st_size <= MAX_BYTES):
        raise ValueError("NOT A BOUNDED ORDINARY WAV")
    return info


def _hash(fd):
    digest = hashlib.sha256()
    os.lseek(fd, 0, os.SEEK_SET)
    while block := os.read(fd, CHUNK):
        digest.update(block)
    return digest.hexdigest()


def _pcm(fd):
    os.lseek(fd, 0, os.SEEK_SET)
    with os.fdopen(os.dup(fd), "rb") as wav:
        if not verify_pcm(wav):
            raise ValueError("EXPECTED EXACT 48K STEREO PCM16 WAV")
    os.lseek(fd, 0, os.SEEK_SET)


def _source_exact(folder_fd, name, fd, identity):
    if (fingerprint(_file(fd)) != identity
            or fingerprint(os.stat(name, dir_fd=folder_fd, follow_symlinks=False)) != identity):
        raise ValueError("SELECTED WAV CHANGED")


def write_selected(owner_root, selected, blank, current_blank):
    """Atomic, no-overwrite private backing copy for one authorized blank.

    `owner_root` is an existing private PX-9-owned directory; the conventional
    owner decides its lifecycle. `current_blank` is a trusted live callback, not
    user-supplied JSON. Physical hardware and source files are never modified.
    """
    name = _filename(blank)
    if not isinstance(selected, Selection) or not IDENTITY.fullmatch(selected.identity):
        raise ValueError("EXACT CREDENZA SELECTION REQUIRED")
    source, folder = clean(selected.path), clean(selected.folder)
    if source.parent != folder or source.suffix.lower() != ".wav":
        raise ValueError("SELECT A DIRECT LOCAL WAV")
    owner_root = clean(owner_root)

    def live():
        if current_blank() != blank:
            raise ValueError("OPTICAL BLANK CHANGED")

    live()
    with directory(owner_root) as dest, directory(folder) as origin:
        private_directory(dest)
        initial_dest = os.fstat(dest)
        fd = os.open(source.name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC, dir_fd=origin)
        try:
            info = _file(fd)
            _source_exact(origin, source.name, fd, selected.identity)
            _pcm(fd)
            if os.fstatvfs(dest).f_bavail * os.fstatvfs(dest).f_frsize < info.st_size + CHUNK:
                raise ValueError("NOT ENOUGH PRIVATE STORAGE")
            temp = ".partial-" + uuid.uuid4().hex
            out = os.open(temp, os.O_RDWR | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600, dir_fd=dest)
            try:
                digest = hashlib.sha256()
                remaining = info.st_size
                while remaining:
                    live()
                    block = os.read(fd, min(remaining, CHUNK))
                    if not block:
                        raise ValueError("SELECTED WAV TRUNCATED")
                    digest.update(block)
                    view = memoryview(block)
                    while view:
                        written = os.write(out, view)
                        if written <= 0:
                            raise OSError("WRITE FAILED")
                        view = view[written:]
                    remaining -= len(block)
                if os.read(fd, 1):
                    raise ValueError("SELECTED WAV GREW")
                os.fsync(out)
                _pcm(out)
                if _file(out).st_size != info.st_size or _hash(out) != digest.hexdigest():
                    raise ValueError("STAGED WAV DID NOT VERIFY")
                with directory(folder) as current_origin, directory(owner_root) as current_dest:
                    private_directory(current_dest)
                    origin_info = os.fstat(origin)
                    current_info = os.fstat(current_origin)
                    dest_info = os.fstat(current_dest)
                    if ((origin_info.st_dev, origin_info.st_ino) != (current_info.st_dev, current_info.st_ino)
                            or (initial_dest.st_dev, initial_dest.st_ino) != (dest_info.st_dev, dest_info.st_ino)):
                        raise ValueError("SOURCE OR OPTICAL DIRECTORY CHANGED")
                    _source_exact(current_origin, source.name, fd, selected.identity)
                    live()
                    # Hard-link commit is atomic and fails if this blank was already written.
                    os.link(temp, name, src_dir_fd=dest, dst_dir_fd=dest, follow_symlinks=False)
                    os.unlink(temp, dir_fd=dest)
                    os.fsync(dest)
                    final = os.fstat(out)
                    if fingerprint(final) != fingerprint(os.stat(name, dir_fd=dest, follow_symlinks=False)):
                        raise ValueError("COMMITTED DISC CHANGED")
                    return WrittenDisc(blank, (owner_root / name).as_uri(), fingerprint(final),
                                       selected.identity, digest.hexdigest(), info.st_size)
            finally:
                os.close(out)
                try:
                    os.unlink(temp, dir_fd=dest)
                except FileNotFoundError:
                    pass
        finally:
            os.close(fd)


def parse_written_receipt(value):
    """Strict receipt schema shared by the Optical and existing Desktop owner."""
    if type(value) is not dict or set(value) != set(WrittenDisc.__dataclass_fields__):
        raise ValueError("EXACT WRITTEN RECEIPT REQUIRED")
    try:
        blank = Blank(**value["blank"])
        receipt = WrittenDisc(**dict(value, blank=blank))
        if (type(blank.instance) is not str or not TOKEN.fullmatch(blank.instance)
                or blank.stock_id != "stock:data-cdr"
                or any(type(getattr(receipt,k)) is not str or not IDENTITY.fullmatch(getattr(receipt,k))
                       for k in ("file_identity","source_identity"))
                or type(receipt.uri) is not str or len(receipt.uri)>4096 or not receipt.uri.startswith("file:///")
                or type(receipt.sha256) is not str or not re.fullmatch(r"[a-f0-9]{64}",receipt.sha256)
                or type(receipt.bytes) is not int or not 44<receipt.bytes<=MAX_BYTES
                or receipt.kind!="px9-data-cdr-written" or receipt.codec!="pcm_s16le" or receipt.format!="wav"):
            raise ValueError("EXACT WRITTEN RECEIPT REQUIRED")
        return receipt
    except (TypeError,KeyError):
        raise ValueError("EXACT WRITTEN RECEIPT REQUIRED") from None


def _open_written(owner_root, receipt, *, digest):
    """Validate private backing and exact stat receipt; optional full digest."""
    if not isinstance(receipt, WrittenDisc):
        raise ValueError("WRITTEN DISC RECEIPT REQUIRED")
    name = _filename(receipt.blank)
    root = clean(owner_root)
    if (receipt.uri != (root / name).as_uri() or receipt.kind != "px9-data-cdr-written"
            or receipt.codec != "pcm_s16le" or receipt.format != "wav"):
        raise ValueError("WRITTEN DISC RECEIPT MISMATCH")
    with directory(root) as dest:
        private_directory(dest)
        fd = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC, dir_fd=dest)
        try:
            info = _file(fd)
            if (info.st_uid != os.getuid() or info.st_mode & 0o077 or info.st_nlink != 1
                    or fingerprint(info) != receipt.file_identity or info.st_size != receipt.bytes):
                raise ValueError("WRITTEN DISC CHANGED")
            _pcm(fd)
            if (digest and _hash(fd) != receipt.sha256) or fingerprint(os.fstat(fd)) != receipt.file_identity:
                raise ValueError("WRITTEN DISC CHANGED")
            _source_exact(dest, name, fd, receipt.file_identity)
            os.lseek(fd, 0, os.SEEK_SET)
            return fd
        except BaseException:
            os.close(fd)
            raise


def reopen_written(owner_root, receipt):
    """Full digest and exact identity verification for explicit handoff/seat."""
    return _open_written(owner_root, receipt, digest=True)


def open_written_metadata(owner_root, receipt):
    """No-follow exact fingerprint and PCM boundary proof for desktop projection.

    The stored receipt's digest was verified when saved. This fast read-only
    check does not rehash the entire file at shell startup; full digest is
    required again on explicit resume and Optical seat, never for playback here.
    """
    return _open_written(owner_root, receipt, digest=False)
