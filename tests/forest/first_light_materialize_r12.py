"""R12: materialize R11-pinned bytes, not a launcher or admission issuer.

Only an exclusive owner-controlled disposable staging directory is supported.
No network, subprocess, arbitrary destination, retry or provider execution.
A failed attempt leaves its new layout spent for owner disposal.
"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import tarfile

import first_light_stage1 as stage

INVENTORY_SHA = "c346e6b36dbab73c6e75c86295700474ec32499b62de27c1e696594c02eafa6f"
BINARY_SHA = "d0758d38ac5882a2c68fd930d0c1220af1952469fa9f30c268746d4021709bf4"
# Ollama 0.32.14 starts the CPU llama-server subprocess from this
# exact release member. Never preserve arbitrary archive executable bits.
RUNNER_MEMBER = "lib/ollama/llama-server"
EXECUTABLE_MEMBERS = frozenset(("bin/ollama", RUNNER_MEMBER))


def regular(path):
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        st = os.fstat(fd)
        stage.require(stat.S_ISREG(st.st_mode) and st.st_uid == os.getuid()
                      and st.st_nlink == 1, "R12_SOURCE_FILE")
        return os.fdopen(fd, "rb")
    except BaseException:
        os.close(fd)
        raise


def copy_exact(source, target, size, digest, deadline, mode=0o400):
    h = hashlib.sha256()
    left = size
    with target.open("xb") as out:
        while left:
            stage.remaining(deadline)
            data = source.read(min(stage.CHUNK, left))
            stage.require(bool(data), "R12_TRUNCATED")
            stage.require(shutil.disk_usage(target.parent).free >= len(data)
                          + stage.DISK_RESERVE, "R12_DISK")
            out.write(data)
            h.update(data)
            left -= len(data)
        stage.require(not source.read(1) and h.hexdigest() == digest,
                      "R12_COPY_DIGEST")
        os.fchmod(out.fileno(), mode)


def materialize(root, deadline):
    """Consume same-run verified staging files; never trust a prior run path.

    The caller must guarantee exclusive custody of root and ancestors during
    this operation. Same-UID hostile concurrent mutation is not contained.
    Returned paths are local references, not native evidence or permission.
    """
    root = Path(root)
    st = root.lstat()
    stage.require(stat.S_ISDIR(st.st_mode) and st.st_uid == os.getuid()
                  and stat.S_IMODE(st.st_mode) == 0o700, "R12_STAGE_ROOT")
    layout = root / "native-layout"
    layout.mkdir(mode=0o700)  # Spend before validation; never replace or resume.
    runtime = layout / "runtime"
    models = layout / "models"
    runtime.mkdir(mode=0o700)
    models.mkdir(mode=0o700)
    with regular(root / "manifest.json") as source:
        raw = source.read(stage.MANIFEST_LIMIT + 1)
    blobs = stage.parse_manifest(raw)
    with regular(root / "runtime.tar") as spool:
        records, links, total = stage.unpack(spool, deadline)
        inventory = json.dumps({"regular": records, "links": links},
                               sort_keys=True, separators=(",", ":")).encode("ascii")
        stage.require(stage.digest_bytes(inventory) == INVENTORY_SHA
                      and records["bin/ollama"][1] == BINARY_SHA,
                      "R12_INVENTORY_PIN")
        stage.require(EXECUTABLE_MEMBERS <= records.keys(), "R12_RUNNER_MISSING")
        stage.require(shutil.disk_usage(root).free >= total + sum(blobs.values())
                      + len(raw) + stage.DISK_RESERVE, "R12_DISK")
        spool.seek(0)
        copied, seen_links = set(), set()
        with tarfile.open(fileobj=spool, mode="r:") as archive:
            for member in archive:
                stage.remaining(deadline)
                name = stage.member_path(member.name)
                if not name:
                    stage.require(member.isdir(), "R12_MEMBER")
                    continue
                target = runtime / name
                if member.isdir():
                    stage.require(name not in records and name not in links,
                                  "R12_MEMBER")
                    target.mkdir(mode=0o700, parents=True, exist_ok=True)
                elif member.isfile():
                    stage.require(name in records and name not in copied,
                                  "R12_MEMBER")
                    size, digest = records[name]
                    stage.require(member.size == size, "R12_MEMBER")
                    target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
                    with archive.extractfile(member) as data:
                        copy_exact(data, target, size, digest, deadline,
                                   0o500 if name in EXECUTABLE_MEMBERS else 0o400)
                    copied.add(name)
                elif member.issym():
                    stage.require(name in links and name not in seen_links
                                  and stage.link_target(name, member.linkname)
                                  == links[name], "R12_MEMBER")
                    seen_links.add(name)
                else:
                    raise stage.Hold("R12_MEMBER")
        stage.require(copied == set(records) and seen_links == set(links),
                      "R12_INVENTORY_INCOMPLETE")
    # Links last: no regular-file output traverses a tar symlink. Normalize
    # to the verified relative in-tree target, never preserve raw link text.
    for name, dest in links.items():
        stage.remaining(deadline)
        target = runtime / name
        target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        target.symlink_to(os.path.relpath(runtime / dest, target.parent))
    for name in links:
        stage.require((runtime / name).exists(), "R12_LINK_TARGET")
    blob_dir = models / "blobs"
    blob_dir.mkdir(mode=0o700)
    for digest, size in blobs.items():
        with regular(root / digest[7:]) as source:
            copy_exact(source, blob_dir / ("sha256-" + digest[7:]),
                       size, digest[7:], deadline)
    manifest = models / "manifests/registry.ollama.ai/library/granite3.3/2b"
    manifest.parent.mkdir(mode=0o700, parents=True)
    # raw already passed exact manifest hash and size validation.
    import io
    copy_exact(io.BytesIO(raw), manifest, len(raw), stage.MANIFEST_SHA, deadline)
    return runtime, models
