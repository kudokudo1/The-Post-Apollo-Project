"""S2 Vulkan candidate: immutable driver inputs and dedicated UID access.

No staging, host ACL changes, driver execution, GPU open, or authorization.
Run in independently verified restricted root as dedicated nonroot payload.
Runtime supplies reviewed byte pins for the complete candidate bundle.
ELF dependency closure and loaded mappings still require independent proof.
"""
from dataclasses import dataclass
import hashlib
import json
import os
import re
import stat
import time
from contextlib import ExitStack

from h14d_resource_witness import require

BUNDLE = "/run/forest-first-light/runtime/vulkan"
ICD = "radv.json"
LOADER = "libvulkan.so.1"
DRIVER = "libvulkan_radeon.so"
MAX_FILES = 64
MAX_BYTES = 2 * 1024**3
_NAME = re.compile(r"lib[A-Za-z0-9_.+-]{1,120}\.so(?:\.[0-9]+)*\Z", re.ASCII)
_SHA = re.compile(r"[0-9a-f]{64}\Z", re.ASCII)
_DIR = os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW | os.O_CLOEXEC


@dataclass(frozen=True, slots=True)
class DriverFile:
    name: str
    size: int
    sha256: str

    def __post_init__(self):
        require(type(self.name) is str and
                (self.name == ICD or _NAME.fullmatch(self.name))
                and type(self.size) is int and 0 < self.size <= MAX_BYTES
                and type(self.sha256) is str and _SHA.fullmatch(self.sha256),
                "SPIRIT_VULKAN_FILE_REFERENCE")


def _inventory(files):
    require(type(files) is tuple and 3 <= len(files) <= MAX_FILES
            and all(type(f) is DriverFile for f in files),
            "SPIRIT_VULKAN_INVENTORY")
    names = {f.name for f in files}
    require(len(names) == len(files) and {ICD, LOADER, DRIVER} <= names
            and sum(f.size for f in files) <= MAX_BYTES,
            "SPIRIT_VULKAN_INVENTORY")
    return names


def _deadline(deadline_ns):
    require(type(deadline_ns) is int and time.monotonic_ns() < deadline_ns,
            "SPIRIT_VULKAN_DEADLINE")


def _file_ref(st):
    require(stat.S_ISREG(st.st_mode) and st.st_uid == 0 and st.st_nlink == 1
            and not st.st_mode & (0o222 | stat.S_ISUID | stat.S_ISGID),
            "SPIRIT_VULKAN_FILE_MODE")
    return (st.st_dev, st.st_ino, st.st_size, st.st_mode, st.st_mtime_ns, st.st_ctime_ns)


def _read_pinned(directory, item, deadline_ns):
    _deadline(deadline_ns)
    fd = os.open(item.name, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC |
                 os.O_NONBLOCK, dir_fd=directory)
    try:
        initial = _file_ref(os.fstat(fd))
        require(initial[2] == item.size, "SPIRIT_VULKAN_FILE_SIZE")
        if item.name == ICD:
            require(item.size <= 4096, "SPIRIT_VULKAN_ICD_SIZE")
        digest = hashlib.sha256()
        remaining = item.size
        data = bytearray()
        while remaining:
            _deadline(deadline_ns)
            chunk = os.read(fd, min(remaining, 1024*1024))
            require(bool(chunk), "SPIRIT_VULKAN_FILE_SHORT")
            digest.update(chunk)
            remaining -= len(chunk)
            if item.name == ICD:
                data.extend(chunk)
        require(not os.read(fd, 1) and digest.hexdigest() == item.sha256
                and _file_ref(os.fstat(fd)) == initial
                and _file_ref(os.stat(item.name, dir_fd=directory,
                                      follow_symlinks=False)) == initial,
                "SPIRIT_VULKAN_FILE_CHANGED")
        return bytes(data)
    finally:
        os.close(fd)


def _unique_pairs(pairs):
    obj = {}
    for key, value in pairs:
        require(key not in obj, "SPIRIT_VULKAN_ICD_DUPLICATE")
        obj[key] = value
    return obj


def verify_icd(data):
    """Canonical single driver manifest; no alternate loader or layer paths."""
    try:
        doc = json.loads(data.decode("utf-8"), object_pairs_hook=_unique_pairs)
    except (ValueError, UnicodeError):
        require(False, "SPIRIT_VULKAN_ICD_INVALID")
    require(type(doc) is dict and set(doc) == {"file_format_version", "ICD"}
            and doc["file_format_version"] == "1.0.0"
            and type(doc["ICD"]) is dict and set(doc["ICD"]) == {"library_path", "api_version"}
            and doc["ICD"]["library_path"] == BUNDLE + "/" + DRIVER
            and type(doc["ICD"]["api_version"]) is str
            and re.fullmatch(r"1\.[234]\.[0-9]{1,5}", doc["ICD"]["api_version"]),
            "SPIRIT_VULKAN_ICD_INVALID")


def verify_staged_bundle(files, *, deadline_ns):
    """Read only the exact immutable staged directory, never host libraries."""
    names = _inventory(files)
    with ExitStack() as stack:
        fd = os.open("/", _DIR)
        stack.callback(os.close, fd)
        for component in BUNDLE.strip("/").split("/"):
            fd = os.open(component, _DIR, dir_fd=fd)
            stack.callback(os.close, fd)
        st = os.fstat(fd)
        require(st.st_uid == 0 and not st.st_mode & 0o222
                and os.fstatvfs(fd).f_flag & os.ST_RDONLY,
                "SPIRIT_VULKAN_BUNDLE_NOT_IMMUTABLE")
        require(set(os.listdir(fd)) == names, "SPIRIT_VULKAN_INVENTORY_CHANGED")
        for item in files:
            data = _read_pinned(fd, item, deadline_ns)
            if item.name == ICD:
                verify_icd(data)
        require(set(os.listdir(fd)) == names
                and os.fstat(fd) == st, "SPIRIT_VULKAN_INVENTORY_CHANGED")
        _deadline(deadline_ns)


def verify_device_dac(*, uid, gid, render_minor, original_node):
    """Check effective DAC for the exact original node, without opening it.

    access() is not a cgroup-device or driver test. Independent Spirit policy
    readback and Vulkan discovery remain required. No permission changes.
    """
    require(type(uid) is int and type(gid) is int and uid > 0 and gid > 0
            and os.getresuid() == (uid,)*3 and os.getresgid() == (gid,)*3
            and not os.getgroups(), "SPIRIT_VULKAN_DEDICATED_IDENTITY")
    require(type(render_minor) is int and 128 <= render_minor <= 255,
            "SPIRIT_VULKAN_RENDER_MINOR")
    name = "renderD" + str(render_minor)
    with ExitStack() as stack:
        fd = os.open("/dev", _DIR)
        stack.callback(os.close, fd)
        dri = os.open("dri", _DIR, dir_fd=fd)
        stack.callback(os.close, dri)
        require(set(os.listdir(dri)) == {name}, "SPIRIT_VULKAN_RENDER_VIEW")
        def check():
            st = os.stat(name, dir_fd=dri, follow_symlinks=False)
            require(stat.S_ISCHR(st.st_mode) and
                    (os.major(st.st_rdev),os.minor(st.st_rdev)) == (226,render_minor)
                    and (st.st_dev,st.st_ino,st.st_rdev) == original_node,
                    "SPIRIT_VULKAN_RENDER_CHANGED")
        check()
        require(os.access(name, os.R_OK | os.W_OK, dir_fd=dri,
                          effective_ids=True, follow_symlinks=False),
                "SPIRIT_VULKAN_RENDER_DAC_HOLD")
        check()
        require(set(os.listdir(dri)) == {name}, "SPIRIT_VULKAN_RENDER_VIEW")


def verify_provider_environment(actual, original_cpu_environment):
    """Exact additive candidate settings; no ambient driver/layer injection.

    Runtime supplies its independently retained clean environment. These
    settings request selection; they do not prove that Ollama honors it.
    """
    require(type(actual) is dict and type(original_cpu_environment) is dict
            and all(type(k) is str and type(v) is str
                    for k,v in original_cpu_environment.items())
            and all(not k.startswith(("VK_", "GGML_", "LD_", "ROCR_", "HIP_", "CUDA_"))
                    and k not in {"OLLAMA_VULKAN", "OLLAMA_LLM_LIBRARY", "GPU_DEVICE_ORDINAL"}
                    for k in original_cpu_environment),
            "SPIRIT_VULKAN_ENVIRONMENT_BASE")
    expected = {**original_cpu_environment,
                "VK_DRIVER_FILES": BUNDLE + "/" + ICD,
                "VK_LOADER_LAYERS_DISABLE": "*",
                "LD_LIBRARY_PATH": BUNDLE,
                "OLLAMA_VULKAN": "1",
                "GGML_VK_VISIBLE_DEVICES": "0"}
    require(actual == expected, "SPIRIT_VULKAN_ENVIRONMENT_CHANGED")
