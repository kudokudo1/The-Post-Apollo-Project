"""Shared strict cgroup controller token parsing, without mutation or IO."""
import re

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


