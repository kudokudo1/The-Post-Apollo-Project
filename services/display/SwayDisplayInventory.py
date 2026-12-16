"""Bounded Sway GET_OUTPUTS inventory. Contains no mutation transport."""
import json
import os
import socket
import struct
import time

HEADER = struct.Struct("=6sII")
MAGIC = b"i3-ipc"
GET_OUTPUTS = 3
MAX_FRAME = 2 * 1024 * 1024
TIMEOUT = 2.0

def read_exact(sock, count, deadline):
    data = bytearray()
    while len(data) < count:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("deadline")
        sock.settimeout(remaining)
        part = sock.recv(count - len(data))
        if not part:
            raise ValueError("truncated frame")
        data.extend(part)
    return data

def mode(raw):
    if not isinstance(raw, dict):
        raise ValueError("mode")
    info = {key: raw.get(key) for key in ("width", "height", "refresh")}
    if any(type(value) is not int or not 0 < value <= limit for value, limit
           in zip(info.values(), (32768, 32768, 10000000))):
        raise ValueError("mode dimensions or refresh")
    return info

def normalize(raw):
    if not isinstance(raw, list) or len(raw) > 64:
        raise ValueError("output count")
    outputs, names = [], set()
    for out in raw:
        if not isinstance(out, dict):
            raise ValueError("output")
        if out.get("non_desktop") is True or out.get("active") is False:
            continue
        name = out.get("name")
        if (out.get("active") is not True or not isinstance(name, str)
                or not 0 < len(name) <= 128 or not name.isascii()
                or not all(c.isalnum() or c in "-_." for c in name)
                or name in names):
            raise ValueError("active connector")
        names.add(name)
        rect = out.get("rect")
        if not isinstance(rect, dict):
            raise ValueError("rectangle")
        rect = {key: rect.get(key) for key in ("x", "y", "width", "height")}
        if any(type(v) is not int or abs(v) > 1000000 for v in rect.values()):
            raise ValueError("rectangle")
        if min(rect["width"], rect["height"]) < 1:
            raise ValueError("rectangle")
        scale = out.get("scale")
        if type(scale) not in (int, float) or not 0 < scale <= 16:
            raise ValueError("scale")
        modes = out.get("modes", [])
        if not isinstance(modes, list) or len(modes) > 1024:
            raise ValueError("mode inventory")
        current = out.get("current_mode")
        outputs.append({"name": name, "rect": rect, "scale": scale,
                        "currentMode": mode(current) if current is not None else None,
                        "modes": [mode(m) for m in modes]})
    return outputs

def observe(path):
    deadline = time.monotonic() + TIMEOUT
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(TIMEOUT)
        sock.connect(path)
        sock.sendall(HEADER.pack(MAGIC, 0, GET_OUTPUTS))
        magic, length, kind = HEADER.unpack(read_exact(sock, HEADER.size, deadline))
        if magic != MAGIC or kind != GET_OUTPUTS or not 0 < length <= MAX_FRAME:
            raise ValueError("invalid frame")
        return normalize(json.loads(read_exact(sock, length, deadline)))

if __name__ == "__main__":
    try:
        outputs = observe(os.environ["SWAYSOCK"])
        result = {"version": 1, "status": "sampled", "outputs": outputs}
    except (KeyError, OSError, ValueError, OverflowError, RecursionError):
        result = {"version": 1, "status": "unavailable"}
    print(json.dumps(result, allow_nan=False, separators=(",", ":")))
