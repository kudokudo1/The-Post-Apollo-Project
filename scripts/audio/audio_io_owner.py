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
HIFI_AUX = "hifi:speaker-aux"


@dataclass(frozen=True)
class OwnedOutput:
    port: str
    epoch: str
    name: str
    serial: str
    node_id: int
    local_speaker_serial: str | None = None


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


# Fixed provider identities, not output-to-destination pairs. A consumer does
# not need to know what created the port it was patched to.
OUTPUT_PROVIDERS = {
    HIFI_AUX: ("post-apollo-media", "owned-hifi.lock", "owned-hifi.aux-audio.json"),
    "px6:main-mix-out": ("post-apollo-px6", "owner", "mix.json"),
    "optical:line-out": ("post-apollo-media", "owned-optical.lock", "owned-optical.audio.json"),
}


def owner_manifest(port):
    provider = OUTPUT_PROVIDERS.get(port)
    if not provider:
        raise ValueError("UNKNOWN PATCH OUTPUT")
    directory, lock_name, manifest = provider
    if os.environ.get("PA_PATCHBAY_PRIVATE") == "1":
        assert_private_graph()
        runtime = Path(os.environ["XDG_RUNTIME_DIR"])
        if port == "px6:main-mix-out":
            return runtime / "mix.json"
    else:
        # Same session admission as the process that owns the mixer nodes.
        from px6_speaker_session import UserGraph
        runtime = UserGraph().runtime
    directory = runtime / directory
    info = directory.lstat()
    if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o700:
        raise ValueError("UNVERIFIED AUDIO OWNER DIRECTORY")
    fd = os.open(directory / lock_name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        lock = os.fstat(fd)
        if not stat.S_ISREG(lock.st_mode) or lock.st_uid != os.getuid() or stat.S_IMODE(lock.st_mode) != 0o600:
            raise ValueError("UNVERIFIED AUDIO OWNER LOCK")
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return directory / manifest
        raise ValueError("AUDIO OWNER NOT RUNNING")
    finally:
        os.close(fd)


def resolve_output(entries, port, epoch, *, for_px6_patch=False):
    if port == HIFI_AUX and not for_px6_patch:
        raise ValueError("HI-FI AUX IS ONLY AVAILABLE TO PX-6 PATCH IN")
    try:
        data = json.loads(secure_read(owner_manifest(port)))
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
        local = row.get("localSpeakerSerial") if port == HIFI_AUX else None
        if port == HIFI_AUX and (name != "post-apollo-hifi-library-speaker-source"
                or not isinstance(local, str) or not re.fullmatch(r"[1-9][0-9]{0,19}", local)):
            raise ValueError("UNVERIFIED HI-FI SPEAKER AUX")
        return OwnedOutput(port, epoch, name, serial, node_id, local)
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
