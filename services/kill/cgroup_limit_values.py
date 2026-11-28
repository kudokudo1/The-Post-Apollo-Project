"""Shared strict controller parsing and read-only block-device identity."""
import re
from pathlib import Path

MAX = 2**63 - 1
IO_FIELDS = ("rbps", "wbps", "riops", "wiops")


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def number(raw, low=0):
    require(type(raw) is str and raw.isascii() and raw.isdecimal()
            and len(raw) <= 19, "invalid controller number")
    n = int(raw)
    require(low <= n <= MAX, "controller number outside bounds")
    return n


def limit_token(raw, low=0):
    return "max" if raw == "max" else number(raw, low)


def device_id(value):
    require(type(value) is str and re.fullmatch(r"[0-9]{1,10}:[0-9]{1,10}", value),
            "invalid block device ID")
    major, minor = (int(n) for n in value.split(":"))
    require(0 < major < 2**20 and 0 <= minor < 2**20
            and value == f"{major}:{minor}", "invalid block device ID")
    return value


def parse_io(raw):
    rows = {}
    for line in raw.splitlines():
        parts = line.split()
        require(len(parts) >= 2, "invalid io.max row")
        dev = device_id(parts[0])
        require(dev not in rows, "duplicate I/O device")
        values = {field: "max" for field in IO_FIELDS}
        seen = set()
        for pair in parts[1:]:
            field, sep, token = pair.partition("=")
            require(sep and field in IO_FIELDS and field not in seen, "invalid I/O field")
            seen.add(field)
            values[field] = limit_token(token, 1)
        rows[dev] = values
    return rows



def device_witness(device):
    """Resolve only a kernel-reported whole block device; reject partitions.

    Disk sequence guards device number reuse where supported. Older kernels
    without diskseq are deliberately not admitted for mutation.
    """
    device_id(device)
    path = Path("/sys/dev/block") / device
    real = path.resolve(strict=True)
    require(str(real).startswith("/sys/devices/") and not (real / "partition").exists(),
            "whole block device required")
    require((real / "dev").read_text().strip() == device, "device identity changed")
    sequence = number((real / "diskseq").read_text().strip(), 1)
    return {"path": str(real), "diskseq": str(sequence)}


def discover_devices(raw, configured):
    """Only group-observed devices, not arbitrary host-wide block devices."""
    candidates = set(configured)
    for line in raw.splitlines():
        fields = line.split()
        if not fields:
            continue
        try:
            candidates.add(device_id(fields[0]))
        except ValueError:
            continue
        require(len(candidates) <= 32, "too many observed block devices")
    require(len(candidates) <= 32, "too many configured block devices")
    result = []
    for dev in sorted(candidates):
        try:
            witness = device_witness(dev)
            if device_witness(dev) == witness:
                result.append({"device": dev, "name": Path(witness["path"]).name,
                               "diskseq": witness["diskseq"]})
        except (OSError, ValueError):
            continue
    return result
