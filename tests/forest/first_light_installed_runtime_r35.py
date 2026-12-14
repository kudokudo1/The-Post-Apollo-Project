"""R35: one original local native-layout from installed runtime and model.

Data-only staging; no execution, systemd, network, downloads or authority.
The caller retains the trusted /usr/local directory and exact selected model
store FDs and exclusive staging custody. Only bin/ollama and lib/ollama are
read from the runtime source. Verify the same complete normalized base
release inventory as R12, not only the server executable. The separate
ROCm 7.2 add-on is not part of this fixed CPU-only payload. Never read or
copy its contents; no accelerator admission, fallback or adoption.
"""
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat

import first_light_stage1 as stage
import first_light_materialize_r12 as r12
import first_light_local_artifact_r33 as r33


# Exact independently observed additive installation layout. The complete
# remaining regular-file/link inventory MUST still equal the original R12
# release pin. No glob, alternate version or arbitrary missing member.
_ROCM_ADDON = "lib/ollama/rocm_v7_2"


def _require(ok, reason):
    stage.require(ok, "R35_" + reason)


def _root_directory(fd):
    info = os.fstat(fd)
    _require(stat.S_ISDIR(info.st_mode) and info.st_uid == 0
             and not info.st_mode & 0o022, "RUNTIME_DIRECTORY")


def _copy_runtime_file(parent, name, target, deadline, budget):
    """Copy once while hashing; all files stay non-executable until pin match."""
    fd = os.open(name, r33._FILE_FLAGS, dir_fd=parent)
    try:
        info = os.fstat(fd)
        _require(stat.S_ISREG(info.st_mode) and info.st_uid == 0
                 and not info.st_mode & 0o022 and info.st_nlink == 1
                 and 0 <= info.st_size <= stage.EXTRACT_LIMIT-budget[0],
                 "RUNTIME_FILE")
        h = hashlib.sha256()
        left = info.st_size
        with target.open("xb") as out:
            os.fchmod(out.fileno(), 0o400)
            while left:
                stage.remaining(deadline)
                block = os.read(fd, min(left, stage.CHUNK))
                _require(bool(block), "RUNTIME_TRUNCATED")
                _require(shutil.disk_usage(target.parent).free >=
                         len(block) + stage.DISK_RESERVE, "DISK")
                h.update(block)
                out.write(block)
                left -= len(block)
            _require(not os.read(fd, 1), "RUNTIME_SIZE_CHANGED")
        after = os.fstat(fd)
        _require((after.st_dev, after.st_ino, after.st_size,
                  after.st_mtime_ns, after.st_ctime_ns) ==
                 (info.st_dev, info.st_ino, info.st_size,
                  info.st_mtime_ns, info.st_ctime_ns), "RUNTIME_CHANGED")
        budget[0] += info.st_size
        return info.st_size, h.hexdigest()
    finally:
        os.close(fd)


def _copy_runtime_tree(parent, prefix, target, deadline, records, links, budget):
    _root_directory(parent)
    _require(len(prefix.split("/")) <= 31, "RUNTIME_DEPTH")
    # scandir streams entries rather than allocating an unbounded list.
    with os.scandir(parent) as entries:
        for entry in entries:
            stage.remaining(deadline)
            budget[1] += 1
            _require(budget[1] <= stage.MAX_MEMBERS, "RUNTIME_MEMBER_LIMIT")
            name = prefix + "/" + entry.name
            _require(stage.member_path(name) == name, "RUNTIME_PATH")
            info = entry.stat(follow_symlinks=False)
            _require(info.st_uid == 0, "RUNTIME_OWNER")
            output = target / entry.name
            if name == _ROCM_ADDON:
                # Only this exact direct directory may be left outside the
                # private CPU payload. Do not enumerate or copy its files.
                # Refuse a substitution by file or symlink.
                _require(stat.S_ISDIR(info.st_mode) and not info.st_mode & 0o022,
                         "RUNTIME_DIRECTORY")
                continue
            if stat.S_ISDIR(info.st_mode):
                child = os.open(entry.name, r33._DIR_FLAGS, dir_fd=parent)
                try:
                    now = os.fstat(child)
                    _require((now.st_dev, now.st_ino) == (info.st_dev, info.st_ino),
                             "RUNTIME_REPLACED")
                    _root_directory(child)
                    output.mkdir(mode=0o700)
                    _copy_runtime_tree(child, name, output, deadline,
                                       records, links, budget)
                finally:
                    os.close(child)
            elif stat.S_ISREG(info.st_mode):
                records[name] = _copy_runtime_file(parent, entry.name, output,
                                                    deadline, budget)
            elif stat.S_ISLNK(info.st_mode):
                # Normalize exactly as R12; never follow source links.
                links[name] = stage.link_target(name, os.readlink(entry.name, dir_fd=parent))
            else:
                raise stage.Hold("R35_RUNTIME_MEMBER_TYPE")


def stage_installed_runtime(install_fd, original_root, *, deadline):
    """Stage the exact official runtime layout from the retained install root.

    A different or partial base installation refuses; matching bin/ollama
    alone is insufficient. The exact R12 inventory hash is the independent
    pin. The known separate ROCm add-on is excluded from staging only.
    The original root must be private and exclusively owned by the caller.
    """
    _require(type(install_fd) is int and install_fd >= 0
             and isinstance(original_root, Path), "INPUT")
    stage.remaining(deadline)
    _root_directory(install_fd)
    info = original_root.lstat()
    _require(stat.S_ISDIR(info.st_mode) and info.st_uid == os.geteuid()
             and stat.S_IMODE(info.st_mode) == 0o700, "DESTINATION_ROOT")
    runtime = original_root / "runtime"
    runtime.mkdir(mode=0o700)
    records, links = {}, {}
    budget = [0, 0]
    try:
        (runtime / "bin").mkdir(mode=0o700)
        bin_fd = os.open("bin", r33._DIR_FLAGS, dir_fd=install_fd)
        try:
            _root_directory(bin_fd)
            records["bin/ollama"] = _copy_runtime_file(
                bin_fd, "ollama", runtime/"bin/ollama", deadline, budget)
        finally:
            os.close(bin_fd)
        _require(records["bin/ollama"][1] == r12.BINARY_SHA, "BINARY_PIN")
        lib_fd = os.open("lib", r33._DIR_FLAGS, dir_fd=install_fd)
        try:
            _root_directory(lib_fd)
            ollama_fd = os.open("ollama", r33._DIR_FLAGS, dir_fd=lib_fd)
            try:
                (runtime/"lib/ollama").mkdir(mode=0o700, parents=True)
                _copy_runtime_tree(ollama_fd, "lib/ollama", runtime/"lib/ollama",
                                   deadline, records, links, budget)
            finally:
                os.close(ollama_fd)
        finally:
            os.close(lib_fd)
        inventory = json.dumps({"regular": records, "links": links},
                               sort_keys=True, separators=(",", ":")).encode("ascii")
        _require(hashlib.sha256(inventory).hexdigest() == r12.INVENTORY_SHA
                 and r12.EXECUTABLE_MEMBERS <= records.keys(), "INVENTORY_PIN")
        # Only an exact pinned release may gain links or executable modes.
        for name, dest in links.items():
            stage.remaining(deadline)
            target = runtime / name
            target.symlink_to(os.path.relpath(runtime/dest, target.parent))
        for name in links:
            _require((runtime/name).exists(), "LINK_TARGET")
        for name in r12.EXECUTABLE_MEMBERS:
            (runtime/name).chmod(0o500)
        stage.remaining(deadline)
        return runtime
    except OSError:
        raise stage.Hold("R35_RUNTIME_IO") from None


def stage_local_layout(install_fd, store_fd, stage_root, *, expected_digest,
                       expected_size, deadline):
    """Compose the existing R15 input layout without sealing or launching.

    Caller owns source capability acquisition and exclusive staging
    directory, and must retire the staging identity before R15 transfer.
    Partial staging is spent; no retry or use of a half-prepared layout.
    """
    _require(isinstance(stage_root, Path), "INPUT")
    stage.remaining(deadline)
    info = stage_root.lstat()
    _require(stat.S_ISDIR(info.st_mode) and info.st_uid == os.geteuid()
             and stat.S_IMODE(info.st_mode) == 0o700, "DESTINATION_ROOT")
    layout = stage_root / "native-layout"
    layout.mkdir(mode=0o700)
    runtime = stage_installed_runtime(install_fd, layout, deadline=deadline)
    models = r33.stage_cherry_model(store_fd, layout,
        expected_digest=expected_digest, expected_size=expected_size,
        deadline=deadline)
    return runtime, models
