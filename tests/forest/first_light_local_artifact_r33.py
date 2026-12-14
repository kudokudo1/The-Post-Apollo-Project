"""R33: stage the selected installed Cherry model into a private original.

No CLI, model loading, network, source mutation or authority. A future
authorized coordinator retains the actual source store descriptor and
exclusive fresh destination custody. Never publish manifest/blob contents.
Reuse R12's exact streaming copy; hosted Granite acquisition stays fixed.
"""
from contextlib import ExitStack, contextmanager
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import stat

import first_light_stage1 as stage
from first_light_materialize_r12 import copy_exact

# Exact selected name reported by the operator's local Ollama inventory.
# No path derived from provider strings, provenance, or arbitrary model names.
MANIFEST_PARTS = ("manifests", "registry.ollama.ai", "library", "Cherry", "Tree")
MAX_MODEL_BYTES = 8 * stage.GIB  # disk-copy ceiling only, NOT memory demand
_CONFIG = "application/vnd.docker.container.image.v1+json"
_MODEL = "application/vnd.ollama.image.model"
_PROJECTOR = "application/vnd.ollama.image.projector"
_LAYER_TYPES = frozenset((_MODEL, _PROJECTOR, *(
    "application/vnd.ollama.image." + name
    for name in ("template", "system", "license", "params", "messages"))))
_DIR_FLAGS = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC
_FILE_FLAGS = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC
_SHA = re.compile(r"[0-9a-f]{64}\Z", re.ASCII)


def _require(ok, reason):
    stage.require(ok, "R33_" + reason)


def _manifest(raw, expected_digest, expected_size):
    """Check exact approved candidate references before any blob is opened."""
    _require(type(expected_digest) is str and _SHA.fullmatch(expected_digest)
             and type(expected_size) is int and 0 < expected_size <= MAX_MODEL_BYTES,
             "PIN")
    _require(type(raw) is bytes and 0 < len(raw) <= stage.MANIFEST_LIMIT
             and hashlib.sha256(raw).hexdigest() == expected_digest, "MANIFEST_DIGEST")
    try:
        obj = json.loads(raw.decode("utf-8"), object_pairs_hook=stage.unique_pairs)
    except (ValueError, UnicodeError, RecursionError):
        raise stage.Hold("R33_MANIFEST_JSON") from None
    _require(type(obj) is dict
             and set(obj) == {"schemaVersion", "mediaType", "config", "layers"}
             and type(obj["schemaVersion"]) is int and obj["schemaVersion"] == 2
             and obj["mediaType"] == "application/vnd.docker.distribution.manifest.v2+json"
             and type(obj["layers"]) is list and 1 <= len(obj["layers"]) <= 16,
             "MANIFEST_LAYOUT")
    blobs = {}
    kinds = []
    for index, entry in enumerate([obj["config"], *obj["layers"]]):
        _require(type(entry) is dict, "DESCRIPTOR")
        keys = {"mediaType", "digest", "size"}
        _require(set(entry) == keys or (
            index > 0 and set(entry) == keys | {"from"}
            and type(entry["from"]) is str and 0 < len(entry["from"]) <= 512),
            "DESCRIPTOR")
        kind, digest, size = entry["mediaType"], entry["digest"], entry["size"]
        _require(type(kind) is str
                 and (kind == _CONFIG if index == 0 else kind in _LAYER_TYPES)
                 and type(digest) is str and stage.DIGEST.fullmatch(digest)
                 and type(size) is int and 0 <= size <= expected_size
                 and digest not in blobs, "DESCRIPTOR")
        if index == 0:
            _require(0 < size <= stage.CHUNK, "CONFIG_SIZE")
        elif kind in (_MODEL, _PROJECTOR):
            _require(size > 0, "MODEL_LAYER_SIZE")
        kinds.append(kind)
        blobs[digest] = size
    _require(kinds.count(_MODEL) == 1 and kinds.count(_PROJECTOR) <= 1
             and sum(blobs.values()) == expected_size, "MODEL_LAYOUT_OR_SIZE")
    return blobs


def _directory(fd, uid):
    info = os.fstat(fd)
    _require(stat.S_ISDIR(info.st_mode) and info.st_uid in (0, uid)
             and not info.st_mode & 0o022, "SOURCE_DIRECTORY")


@contextmanager
def _source_file(store_fd, parts, uid):
    """Open only fixed names/digest-derived names beneath the retained store."""
    with ExitStack() as stack:
        parent = store_fd
        for part in parts[:-1]:
            fd = os.open(part, _DIR_FLAGS, dir_fd=parent)
            stack.callback(os.close, fd)
            _directory(fd, uid)
            parent = fd
        fd = os.open(parts[-1], _FILE_FLAGS, dir_fd=parent)
        try:
            info = os.fstat(fd)
            _require(stat.S_ISREG(info.st_mode) and info.st_uid in (0, uid)
                     and not info.st_mode & 0o022 and info.st_nlink == 1,
                     "SOURCE_FILE")
            # Keep original FD through exact byte copy; no source path reopen.
            with os.fdopen(fd, "rb", closefd=False) as source:
                yield source, info
            after = os.fstat(fd)
            _require((after.st_dev, after.st_ino, after.st_size,
                      after.st_mtime_ns, after.st_ctime_ns) ==
                     (info.st_dev, info.st_ino, info.st_size,
                      info.st_mtime_ns, info.st_ctime_ns), "SOURCE_CHANGED")
        finally:
            os.close(fd)


def stage_cherry_model(store_fd, original_root, *, expected_digest, expected_size,
                       deadline):
    """Copy one exact candidate from the original retained local model store.

    Digest is supplied by the authorized future caller, not a repository
    publication or an authority claim. Only the fresh owner-controlled
    destination is written. No hardlinks to mutable source bytes.
    Returns the staged model root, not a native grant or resource receipt.
    """
    _require(type(store_fd) is int and store_fd >= 0
             and isinstance(original_root, Path), "INPUT")
    _require(type(expected_digest) is str and _SHA.fullmatch(expected_digest)
             and type(expected_size) is int and 0 < expected_size <= MAX_MODEL_BYTES,
             "PIN")
    stage.remaining(deadline)
    original = original_root.lstat()
    _require(stat.S_ISDIR(original.st_mode) and original.st_uid == os.geteuid()
             and stat.S_IMODE(original.st_mode) == 0o700, "DESTINATION_ROOT")
    uid = os.fstat(store_fd).st_uid
    _directory(store_fd, uid)
    # Spend a fresh destination before acquisition; no adoption or resume.
    models = original_root / "models"
    models.mkdir(mode=0o700)
    try:
        with _source_file(store_fd, MANIFEST_PARTS, uid) as (source, info):
            _require(0 < info.st_size <= stage.MANIFEST_LIMIT, "MANIFEST_SIZE")
            raw = source.read(stage.MANIFEST_LIMIT + 1)
            _require(len(raw) == info.st_size, "MANIFEST_SIZE")
        blobs = _manifest(raw, expected_digest, expected_size)
        stage.remaining(deadline)
        _require(shutil.disk_usage(models).free >= expected_size + len(raw)
                 + stage.DISK_RESERVE, "DISK")
        blob_dir = models / "blobs"
        blob_dir.mkdir(mode=0o700)
        for digest, size in blobs.items():
            name = "sha256-" + digest[7:]
            with _source_file(store_fd, ("blobs", name), uid) as (source, info):
                _require(info.st_size == size, "BLOB_SIZE")
                copy_exact(source, blob_dir / name, size, digest[7:], deadline)
        manifest = models.joinpath(*MANIFEST_PARTS)
        manifest.parent.mkdir(mode=0o700, parents=True)
        # Manifest last: no usable named model until all referenced bytes match.
        copy_exact(io.BytesIO(raw), manifest, len(raw), expected_digest, deadline)
        stage.remaining(deadline)
        return models
    except OSError:
        raise stage.Hold("R33_LOCAL_ARTIFACT_IO") from None
