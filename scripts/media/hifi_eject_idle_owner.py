#!/usr/bin/env python3
"""Explicit recovery for an empty legacy or outdated managed Library player."""
from __future__ import annotations

import argparse
import fcntl
import json
import os
from pathlib import Path
import select
import signal
import socket
import stat
import struct

from dedicated_hifi_gain import CONFIG_NAME, SOCKET_NAME, MPD
from hifi_owner_identity import birth_ticks
from hifi_persistent_player import inspect as inspect_managed
from media_controller_cli import send
from media_controller_server import default_socket


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def peer(connection):
    pid, uid, _ = struct.unpack("3i", connection.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
    require(pid > 1 and uid == os.getuid(), "PLAYER IDENTITY NOT VERIFIED")
    return pid


def argv(pid):
    return Path(f"/proc/{pid}/cmdline").read_bytes().rstrip(b"\0").decode().split("\0")


def dedicated_lock(path):
    info = path.lstat()
    require(stat.S_ISREG(info.st_mode) and info.st_uid == os.getuid() and not info.st_mode & 0o077,
            "PLAYER LOCK NOT VERIFIED")
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW)
    try:
        actual = os.fstat(fd)
        require((actual.st_dev, actual.st_ino) == (info.st_dev, info.st_ino), "PLAYER LOCK CHANGED")
        try:
            fcntl.flock(fd, fcntl.LOCK_SH | fcntl.LOCK_NB)
        except BlockingIOError:
            return info
        raise RuntimeError("NO DEDICATED PLAYER HOLDS THE LOCK")
    finally:
        os.close(fd)


def verify_empty_queue(endpoint, child):
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(1.5)
        connection.connect(str(endpoint))
        require(peer(connection) == child, "DEDICATED MPD IDENTITY CHANGED")
        with connection.makefile("rb") as reader:
            require(reader.readline(256).startswith(b"OK MPD "), "DEDICATED MPD NOT VERIFIED")
            connection.sendall(b"status\n")
            fields = {}
            for _ in range(96):
                line = reader.readline(4096)
                if line == b"OK\n":
                    break
                name, sep, value = line.partition(b": ")
                require(sep, "DEDICATED MPD STATUS NOT VERIFIED")
                fields[name] = value.strip()
            else:
                raise RuntimeError("DEDICATED MPD STATUS NOT VERIFIED")
        require(fields.get(b"state") == b"stop", "PLAYER IS NOT STOPPED")
        require(fields.get(b"playlistlength") == b"0", "QUEUE IS NOT EMPTY")


def legacy_sources(command):
    if "--guarded-deck-radio" in command:
        return {"local-mpd", "radio-browser", "direct-stream"}
    return {"local-mpd"}


def verify_managed_identity(expected_peer):
    player = inspect_managed("library")
    require(player.get("state") == "ready" and player.get("peer") == expected_peer,
            "LIBRARY PLAYER CHANGED // CHECK AGAIN")


def verify_idle_snapshot(snapshot, *, managed=False):
    session = snapshot.get("session") or {}
    if managed:
        require("libraryFolder" not in snapshot, "LIBRARY PLAYER ALREADY CURRENT")
        require(session.get("observed") is True, "LIBRARY PLAYBACK NOT VERIFIED")
    require(not snapshot.get("loaded") and session.get("state") in {"unloaded", "stop"},
            "PLAYER IS BUSY OR MEDIA IS LOADED")


def candidate(path, managed_peer=None):
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(1.5)
        connection.connect(str(path))
        pid = peer(connection)
    birth = birth_ticks(pid)
    identity = f"{pid}:{birth}"
    expected_script = Path(__file__).resolve().with_name("dedicated_hifi_owner.py")
    command = argv(pid)
    require(len(command) > 4 and command[1] == "-B" and command[3] == "--run"
            and Path(command[2]).resolve() == expected_script, "NOT A LEGACY HI-FI PLAYER")
    expected_sources = legacy_sources(command)
    if managed_peer:
        require(identity == managed_peer and expected_sources == {"local-mpd"},
                "NOT THE EXPECTED MANAGED LIBRARY PLAYER")
        verify_managed_identity(managed_peer)
    else:
        parent = Path(f"/proc/{pid}/status").read_text().splitlines()
        require(any(line.split() == ["PPid:", "1"] for line in parent),
                "PLAYER STILL ATTACHED TO ITS ORIGINAL DECK")
    lock = dedicated_lock(path.with_suffix(".lock"))
    descriptors = Path(f"/proc/{pid}/fd")
    def matches_lock(entry):
        try:
            fd = entry.stat()
            return (fd.st_dev, fd.st_ino) == (lock.st_dev, lock.st_ino)
        except FileNotFoundError:
            return False
    require(any(matches_lock(entry) for entry in descriptors.iterdir()), "PLAYER LOCK OWNER NOT VERIFIED")
    sources = send(path, "sources", owner_peer=identity)
    require(sources.get("ok") and {x.get("id") for x in sources["result"]["sources"]} == expected_sources,
            "LEGACY HI-FI PROFILE NOT VERIFIED")
    result = send(path, "snapshot", owner_peer=identity)
    snapshot = result.get("result") or {}
    require(result.get("ok") and isinstance(snapshot, dict), "LIBRARY STATUS NOT VERIFIED")
    verify_idle_snapshot(snapshot, managed=bool(managed_peer))
    children = Path(f"/proc/{pid}/task/{pid}/children").read_text().split()
    require(len(children) == 1, "DEDICATED MPD CHILD NOT VERIFIED")
    child = int(children[0])
    child_birth = birth_ticks(child)
    child_args = argv(child)
    require(len(child_args) == 3 and child_args[1] == "--no-daemon" and
            os.path.samefile(f"/proc/{child}/exe", MPD), "DEDICATED MPD CHILD NOT VERIFIED")
    config = Path(child_args[2])
    runtime = path.parent.parent
    require(config.name == CONFIG_NAME and config.parent.parent == runtime and
            config.parent.name.startswith("owned-hifi-") and not config.parent.is_symlink(),
            "DEDICATED MPD SOCKET NOT VERIFIED")
    verify_empty_queue(config.with_name(SOCKET_NAME), child)
    require(birth_ticks(pid) == birth and birth_ticks(child) == child_birth, "PLAYER IDENTITY CHANGED")
    return pid, f"{identity}:{child}:{child_birth}"


def eject(path, ticket, managed_peer=None):
    check = lambda: candidate(path, managed_peer) if managed_peer else candidate(path)
    pid, observed = check()
    require(ticket == observed, "PLAYER CHANGED // CHECK AGAIN")
    descriptor = os.pidfd_open(pid)
    try:
        require(not select.select([descriptor], [], [], 0)[0] and check() == (pid, ticket),
                "PLAYER CHANGED // CHECK AGAIN")
        signal.pidfd_send_signal(descriptor, signal.SIGTERM)
        require(bool(select.select([descriptor], [], [], 5)[0]), "STOP NOT CONFIRMED // NO FORCE STOP")
        require(not os.path.lexists(path), "OLD PLAYER EXITED // SOCKET STILL PRESENT")
        try:
            dedicated_lock(path.with_suffix(".lock"))
        except RuntimeError as error:
            if str(error) != "NO DEDICATED PLAYER HOLDS THE LOCK":
                raise
        else:
            raise RuntimeError("LOCK STILL IN USE")
    finally:
        os.close(descriptor)


def run(ticket=None, managed_peer=None):
    shared = default_socket()
    path = shared.with_name("owned-hifi.sock")
    runtime = path.parent.parent
    for boundary in (runtime, path.parent):
        info = boundary.lstat()
        require(stat.S_ISDIR(info.st_mode) and info.st_uid == os.getuid()
                and not info.st_mode & 0o077 and boundary.resolve() == boundary,
                "DEDICATED PLAYER RUNTIME NOT VERIFIED")
    if ticket is None:
        _, observed = candidate(path, managed_peer)
        return {"ready": True, "ticket": observed, "message": (
            "LIBRARY UPDATE READY // PRESS EJECT" if managed_peer else "EJECT IDLE LIBRARY PLAYER")}
    eject(path, ticket, managed_peer)
    return {"ready": False, "finished": True, "message": "PLAYER EJECTED"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--probe", action="store_true")
    group.add_argument("--eject", metavar="VERIFIED_IDENTITY")
    parser.add_argument("--managed-peer", metavar="PID:BIRTH")
    args = parser.parse_args()
    try:
        result = run(args.eject, args.managed_peer)
    except (FileNotFoundError, ConnectionRefusedError):
        result = {"ready": False, "message": "NO VERIFIED OLDER PLAYER TO EJECT"}
    except (RuntimeError, KeyError, TypeError, ValueError, OSError) as error:
        result = {"ready": False, "message": str(error) if type(error) is RuntimeError
                  else "PLAYER RECOVERY COULD NOT BE VERIFIED"}
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
