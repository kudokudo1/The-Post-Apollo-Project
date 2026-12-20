"""Resolve consumer access to a graph endpoint exported by an owned audio session."""
from dataclasses import dataclass
import fcntl
import json
import os
from pathlib import Path
import re
import stat

from media_deck_patch import assert_private_graph, ports, links, props

NODE = "PipeWire:Interface:Node"
CHANNELS = ("FL", "FR")


@dataclass(frozen=True)
class OwnedOutput:
    port: str
    epoch: str
    name: str
    serial: str
    node_id: int


def secure_read(path):
    fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        info = os.fstat(fd)
        if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid()
                or stat.S_IMODE(info.st_mode) != 0o600 or not 0 < info.st_size < 16384):
            raise ValueError("UNVERIFIED AUDIO OWNER FILE")
        return os.read(fd, 16384)
    finally:
        os.close(fd)


def owner_manifest():
    if os.environ.get("PA_PATCHBAY_PRIVATE") == "1":
        assert_private_graph()
        return Path(os.environ["XDG_RUNTIME_DIR"]) / "mix.json"
    # Same session admission as the process that owns the mixer nodes.
    from px6_speaker_session import UserGraph
    session = UserGraph()
    info = session.directory.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o700:
        raise ValueError("UNVERIFIED AUDIO OWNER DIRECTORY")
    fd = os.open(session.directory / "owner", os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        lock = os.fstat(fd)
        if not stat.S_ISREG(lock.st_mode) or lock.st_uid != os.getuid() or stat.S_IMODE(lock.st_mode) != 0o600:
            raise ValueError("UNVERIFIED AUDIO OWNER LOCK")
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return session.directory / "mix.json"
        raise ValueError("AUDIO OWNER NOT RUNNING")
    finally:
        os.close(fd)


def resolve_output(entries, port, epoch):
    try:
        data = json.loads(secure_read(owner_manifest()))
        if not isinstance(data, dict) or data.get("version") != 1 or not re.fullmatch(r"[a-f0-9]{32}", epoch):
            raise ValueError("UNVERIFIED AUDIO OWNER")
        row = data["audioOutputs"][port]
        if row["epoch"] != epoch or row["kind"] != "stereo-sink-monitor":
            raise ValueError("AUDIO OUTPUT OWNER CHANGED")
        name, serial, node_id = row["name"], row["serial"], row["id"]
        if (type(node_id) is not int or node_id < 1 or not isinstance(name, str)
                or not re.fullmatch(r"[1-9][0-9]{0,19}", serial)):
            raise ValueError("UNVERIFIED AUDIO OUTPUT")
        exact = [x for x in entries if x["type"] == NODE and x["id"] == node_id
                 and props(x).get("node.name") == name and str(props(x).get("object.serial")) == serial
                 and props(x).get("media.class") == "Audio/Sink"]
        if len(exact) != 1:
            raise ValueError("AUDIO OUTPUT DISCONNECTED")
        ports(entries, node_id, "out", monitor=True)
        return OwnedOutput(port, epoch, name, serial, node_id)
    except (KeyError, TypeError, OSError, RuntimeError) as err:
        raise ValueError("NO VERIFIED PATCH OUTPUT") from err


def record_link(entries, output, capture_name):
    if resolve_output(entries, output.port, output.epoch) != output:
        raise ValueError("AUDIO OUTPUT OWNER CHANGED")
    capture = [x for x in entries if x["type"] == NODE and props(x).get("node.name") == capture_name
               and props(x).get("media.class") == "Stream/Input/Audio"]
    if len(capture) != 1:
        return False
    try:
        recv = ports(entries, capture[0]["id"], "in")
    except ValueError:
        return False
    monitor = ports(entries, output.node_id, "out", monitor=True)
    return ({pair for pair in links(entries).values() if pair[1] in recv.values()}
            == {(monitor[ch], recv[ch]) for ch in CHANNELS})
