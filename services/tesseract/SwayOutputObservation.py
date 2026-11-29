#!/usr/bin/env python3
"""One bounded, read-only GET_OUTPUTS observation; never sends commands."""
import json
import os
import socket
import struct
import time

HEADER = struct.Struct("=6sII")
MAGIC = b"i3-ipc"
GET_OUTPUTS = 3
MAX_FRAME = 2 * 1024 * 1024
MAX_OUTPUTS = 64
MAX_LAYERS = 512
TIMEOUT = 2.0


def receive(sock, count, deadline):
    data = bytearray()
    while len(data) < count:
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise TimeoutError("deadline")
        sock.settimeout(remaining)
        part = sock.recv(count - len(data))
        if not part:
            raise ConnectionError("truncated")
        data.extend(part)
    return bytes(data)


def observe(path):
    deadline = time.monotonic() + TIMEOUT
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
        sock.settimeout(TIMEOUT)
        sock.connect(path)
        sock.settimeout(max(0.001, deadline - time.monotonic()))
        sock.sendall(HEADER.pack(MAGIC, 0, GET_OUTPUTS))
        magic, length, kind = HEADER.unpack(receive(sock, HEADER.size, deadline))
        if magic != MAGIC or kind != GET_OUTPUTS or not 0 < length <= MAX_FRAME:
            raise ValueError("invalid IPC frame")
        raw = receive(sock, length, deadline)
    return normalize(json.loads(raw))


def rectangle(value, allow_zero=False):
    if not isinstance(value, dict):
        raise ValueError("invalid rectangle")
    rect = {key: value.get(key) for key in ("x", "y", "width", "height")}
    if any(type(v) is not int or abs(v) > 1000000 for v in rect.values()):
        raise ValueError("invalid coordinate")
    minimum = 0 if allow_zero else 1
    if rect["width"] < minimum or rect["height"] < minimum:
        raise ValueError("invalid size")
    return rect


def label(value, allow_empty=False):
    if not isinstance(value, str) or not (0 if allow_empty else 1) <= len(value) <= 256:
        raise ValueError("invalid label")
    if any(ord(c) < 32 or ord(c) == 127 for c in value):
        raise ValueError("invalid label")
    return value


def normalize(raw):
    if not isinstance(raw, list) or len(raw) > MAX_OUTPUTS:
        raise ValueError("invalid inventory")
    outputs, names = [], set()
    total_layers = 0
    for output in raw:
        if not isinstance(output, dict):
            raise ValueError("invalid output")
        # Sway serializes non-desktop devices without an active/rect field.
        if output.get("non_desktop") is True:
            continue
        if type(output.get("active")) is not bool:
            raise ValueError("invalid output")
        if not output["active"]:
            continue
        name = label(output.get("name"))
        if name in names:
            raise ValueError("duplicate output")
        names.add(name)
        scale = output.get("scale")
        if type(scale) not in (int, float) or not 0 < scale <= 16:
            raise ValueError("invalid scale")
        transform = label(output.get("transform"))
        if transform not in ("normal", "90", "180", "270", "flipped",
                             "flipped-90", "flipped-180", "flipped-270"):
            raise ValueError("invalid transform")
        layers = output.get("layer_shell_surfaces")
        supported = layers is not None
        if not supported:
            layers = []
        if not isinstance(layers, list):
            raise ValueError("invalid layers")
        total_layers += len(layers)
        if total_layers > MAX_LAYERS:
            raise ValueError("too many layers")
        observations = []
        for layer in layers:
            if not isinstance(layer, dict) or layer.get("layer") not in (
                    "background", "bottom", "top", "overlay"):
                raise ValueError("invalid layer")
            observations.append({
                "namespace": label(layer.get("namespace"), allow_empty=True),
                "layer": layer["layer"],
                "extent": rectangle(layer.get("extent"), allow_zero=True),
            })
        outputs.append({
            "name": name, "rect": rectangle(output.get("rect")),
            "scale": scale, "transform": transform,
            "layerInventoryAvailable": supported, "layers": observations,
        })
    return {"version": 1, "status": "sampled", "outputs": outputs}


def main():
    # No fallback discovery, shell commands, retries, subscriptions or writes.
    path = os.environ.get("SWAYSOCK")
    try:
        result = observe(path) if path else {"version": 1, "status": "unavailable", "reason": "NO_SWAYSOCK"}
    except (OSError, ValueError, ConnectionError, OverflowError, RecursionError):
        result = {"version": 1, "status": "unavailable", "reason": "IPC_READ_FAILED"}
    print(json.dumps(result, ensure_ascii=True, allow_nan=False, separators=(",", ":")))


if __name__ == "__main__":
    main()
