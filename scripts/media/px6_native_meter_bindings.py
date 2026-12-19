#!/usr/bin/env python3
"""Publish only exact owned PX-6 playback serials; no graph or audio writes."""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path

from headless_mpd import MediaBackendError
from native_pipewire_evidence import pipewire_objects

_NAMES = {
    "library": "mpd.post-apollo-hifi-owned",
    "radio": "mpd.post-apollo-hifi-radio-owned",
    "weather": "mpd.post-apollo-weather-radio-owned",
}


def owner_pid(peer: str) -> str:
    match = re.fullmatch(r"([1-9][0-9]{0,9}):([0-9]{1,20})", peer)
    if not match:
        return ""
    pid = match[1]
    proc = Path("/proc") / pid
    try:
        fields = (proc / "stat").read_text().rsplit(") ", 1)[-1].split()
        if proc.stat().st_uid != os.getuid() or fields[19] != match[2]:
            return ""
    except (OSError, ValueError, IndexError):
        return ""
    return pid


def properties(obj: dict) -> dict:
    info = obj.get("info")
    value = info.get("props") if isinstance(info, dict) else None
    return value if isinstance(value, dict) else {}


def bind(objects: list, role: str, pid: str) -> str:
    """Fail closed on duplicate name, missing Client, or conflicting PID."""
    if not pid:
        return ""
    clients: dict = {}
    streams = []
    for record in objects:
        if not isinstance(record, dict):
            continue
        props = properties(record)
        if record.get("type") == "PipeWire:Interface:Client":
            clients[str(record.get("id"))] = props
        if (record.get("type") == "PipeWire:Interface:Node"
                and props.get("media.class") == "Stream/Output/Audio"
                and props.get("node.name") == _NAMES[role]):
            streams.append(props)
    if len(streams) != 1:
        return ""
    stream = streams[0]
    client = clients.get(str(stream.get("client.id")), {})
    client_pid = client.get("pipewire.sec.pid") or client.get("application.process.id")
    node_pid = stream.get("application.process.id")
    if str(client_pid) != pid or (node_pid is not None and str(node_pid) != pid):
        return ""
    raw = str(stream.get("object.serial"))
    return raw if re.fullmatch(r"[1-9][0-9]{0,19}", raw) and int(raw) < 1 << 64 else ""


def main(argv: list[str]) -> int:
    if len(argv) not in (2, 3):
        return 2
    roles = dict(zip(_NAMES, argv))
    pids = {role: owner_pid(peer) for role, peer in roles.items()}
    if not any(pids.values()):
        print("{}")
        return 0
    try:
        objects = pipewire_objects()
    except (MediaBackendError, ValueError, RuntimeError, OSError):
        return 1
    result = {}
    for role, peer in roles.items():
        pid = pids[role]
        serial = bind(objects, role, pid) if pid and owner_pid(peer) == pid else ""
        if serial:
            result[role] = serial
    print(json.dumps(result, separators=(",", ":")))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
