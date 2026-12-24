#!/usr/bin/env python3
"""Read-only USB block-storage presence in this process's mount namespace.
No device nodes, contents, filesystem labels, serial numbers or mount actions.
"""
import hashlib
import json
from pathlib import Path
import re
import sys
import time

DEV = re.compile(r"\d+:\d+\Z")
DIGITS = re.compile(r"\d+\Z")


def read(path):
    return path.read_text(encoding="ascii").strip()


def mount_devices(path):
    try:
        rows = path.read_text(encoding="utf-8", errors="replace").splitlines()
        if not rows:
            return None
        result = set()
        for row in rows:
            fields = row.split()
            if len(fields) < 7 or not DEV.fullmatch(fields[2]) or "-" not in fields:
                return None
            result.add(fields[2])
        return result
    except OSError:
        return None


def usb_attachment(disk):
    for parent in disk.parents:
        if not (parent / "idVendor").is_file() or not (parent / "idProduct").is_file():
            continue
        if (parent / "subsystem").resolve(strict=True).name != "usb":
            continue
        bus, address = read(parent / "busnum"), read(parent / "devnum")
        if not DIGITS.fullmatch(bus) or not DIGITS.fullmatch(address):
            return None
        # Per-attachment OS identity. The sysfs inode and address are scoped
        # to this connection, not a durable serial, and are never exported.
        return (parent, parent.stat().st_ino, bus, address)
    return None


def disk_mount_state(disk, mounted):
    if mounted is None:
        return "unknown"
    try:
        nodes = [disk, *(p for p in disk.iterdir() if (p / "partition").is_file())]
        unknown = False
        for node in nodes:
            dev = read(node / "dev")
            if not DEV.fullmatch(dev):
                return "unknown"
            if dev in mounted:
                return "mounted"
            if any((node / "holders").iterdir()):
                unknown = True  # dm/RAID/other indirection not inferred.
        return "unknown" if unknown else "unmounted"
    except OSError:
        return "unknown"


def inventory(root=Path("/sys/block"), mountinfo=Path("/proc/self/mountinfo")):
    mounted = mount_devices(mountinfo)
    try:
        entries = sorted(root.iterdir())
        if len(entries) > 1024:
            return {"version": 1, "ok": False, "devices": []}
    except OSError:
        return {"version": 1, "ok": False, "devices": []}
    groups = {}
    for entry in entries:
        attachment = None
        try:
            disk = entry.resolve(strict=True)
            if (disk / "partition").exists():
                continue
            attachment = usb_attachment(disk)
            if not attachment:
                continue
            event = read(disk / "uevent").splitlines()
            if "DEVTYPE=disk" not in event or int(read(disk / "size")) <= 0:
                continue
            seq = read(disk / "diskseq")
            if not DIGITS.fullmatch(seq) or int(seq) <= 0:
                raise ValueError("no verified kernel block epoch")
            state = disk_mount_state(disk, mounted)
            # Verify the same live attachment and block instance after reads.
            if usb_attachment(disk) != attachment or read(disk / "diskseq") != seq or entry.resolve(strict=True) != disk:
                raise ValueError("attachment changed during snapshot")
            opaque = hashlib.sha256(repr(attachment).encode()).hexdigest()
            groups.setdefault(opaque, []).append(state)
        except (OSError, ValueError):
            # An observed USB candidate whose metadata is incomplete is an
            # unknown census, not proof that a previously visible drive left.
            if attachment and entry.exists():
                return {"version": 1, "ok": False, "devices": []}
            # Ordinary removal during a census cannot create a phantom disk.
            continue
    devices = []
    for opaque, states in sorted(groups.items()):
        state = "mounted" if "mounted" in states else "unknown" if "unknown" in states else "unmounted"
        devices.append({"id": opaque, "mountState": state})
    if len(devices) > 64:
        return {"version": 1, "ok": False, "devices": []}
    return {"version": 1, "ok": True, "devices": devices}


def main():
    if sys.argv[1:] not in (["--watch"], ["--once"]):
        return 2
    previous = None
    while True:
        snapshot = json.dumps(inventory(), separators=(",", ":"), sort_keys=True)
        if snapshot != previous:
            print(snapshot, flush=True)
            previous = snapshot
        if sys.argv[1:] == ["--once"]:
            return 0
        # One low-frequency local metadata census; no elevated or per-device
        # polling, no file-system traversal. The process blocks between reads.
        time.sleep(3.0)


if __name__ == "__main__":
    sys.exit(main())
