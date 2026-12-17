#!/usr/bin/env python3
"""Independent Hi-Fi owner; local-only unless guarded Deck radio is explicitly enabled."""
from __future__ import annotations

import argparse
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import select
import signal
import socket
import stat
import struct
import subprocess
import tempfile
import time

from dedicated_hifi_gain import (CONFIG_NAME, OUTPUT_NAME, SOCKET_NAME, MPD,
                                 DedicatedHifiGain, HifiGainError, dedicated_config)
from headless_mpd import MediaBackendError, MpdBackend
from direct_stream_source import DirectHttpsStreamSource
from radio_stream_relay import RadioStreamRelay
from media_controller import MediaController
from media_controller_server import HiFiServer, default_socket, prepare_directory
from hifi_owner_identity import birth_ticks

PIPEWIRE = Path("/usr/bin/pipewire")
PW_DUMP = "/usr/bin/pw-dump"
DECK_PRESET = "https://ice5.somafm.com/groovesalad-128-mp3"


class OwnedMpdBackend(MpdBackend):
    def __init__(self, gain, guarded_radio=False):
        self.gain = gain
        if guarded_radio:
            self.required_kinds = (*self.required_kinds, "mpd-guarded-radio")
        self.timeout = 1.0

    def connect(self):
        try:
            return self.gain.connect_owned()
        except (HifiGainError, OSError):
            raise MediaBackendError("BACKEND_OFFLINE", "Dedicated Hi-Fi owner unavailable") from None

    required_kinds = ("mpd-local-track",)


class GuardedDeckPreset(DirectHttpsStreamSource):
    def __init__(self, backend, relay):
        super().__init__(backend)
        self.relay = relay

    def inspect(self, media_ref):
        item = super().inspect(media_ref)
        if item["ref"]["id"] != DECK_PRESET:
            raise MediaBackendError("UNSUPPORTED", "Only the built-in Deck preset is admitted")
        return item

    def prepare(self, media_ref):
        item = self.inspect(media_ref)
        return {"requiredKind": "mpd-guarded-radio", "uri": self.relay.register(DECK_PRESET),
                "item": item}


class OwnedLocalController(MediaController):
    def __init__(self, backend, dedicated_gain, radio_relay=None):
        super().__init__(backend=backend, dedicated_gain=dedicated_gain, radio_relay=radio_relay)
        self.allowed = {"local-mpd"}
        if radio_relay is not None:
            self.allowed.update(("radio-browser", "direct-stream"))
            self.sources["direct-stream"] = GuardedDeckPreset(backend, radio_relay)

    def dispatch(self, op, args=None):
        args = {} if args is None else args
        if not isinstance(args, dict):
            raise MediaBackendError("INVALID_REQUEST", "Expected object")
        ref = args.get("ref") or {}
        if (not isinstance(ref, dict)
                or ref.get("source", "local-mpd") not in tuple(self.allowed)
                or args.get("source", "local-mpd") not in tuple(self.allowed)
                or args.get("client", "default") != "default"
                or op in ("audio_evidence", "list")
                or args.get("autoplay", False) is not False):
            raise MediaBackendError("UNSUPPORTED", "Source/action not admitted to this independent Deck owner")
        if op == "sources":
            return {"sources": [self.sources[source].describe() for source in sorted(self.allowed)]}
        return super().dispatch(op, args)


def strict_mpd_env(root, serial, base=None):
    # For the MPD child only. The native PipeWire stream sees these properties
    # before WirePlumber links it, including on any attempted reopen.
    config_home = root / "pw-config"
    rules = config_home / "pipewire/client.conf.d"
    rules.mkdir(parents=True)
    (rules / "90-hifi-strict.conf").write_text(f"""stream.rules = [
        {{ matches = [ {{ node.name = "mpd.{OUTPUT_NAME}" }} ]
          actions = {{ update-props = {{
            target.object = "{serial}"
            node.dont-fallback = true
            node.dont-reconnect = true
            node.dont-move = true
          }} }} }}
    ]\n""", encoding="utf-8")
    env = {key: value for key, value in (os.environ if base is None else base).items()
           if not key.startswith("PIPEWIRE_CONFIG_") and key != "PIPEWIRE_PROPS"}
    env["XDG_CONFIG_HOME"] = str(config_home)
    return env


def peer(path: Path) -> tuple[int, int]:
    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as client:
        client.settimeout(0.5)
        client.connect(str(path))
        return struct.unpack("3i", client.getsockopt(socket.SOL_SOCKET,
            socket.SO_PEERCRED, struct.calcsize("3i")))[:2]


def owned_socket(path: Path) -> tuple[int, int]:
    info = path.lstat()
    if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.getuid():
        raise RuntimeError("PipeWire socket is not a local user-owned socket")
    return info.st_dev, info.st_ino


@contextmanager
def pin_graph(runtime: Path, root: Path):
    # Pin the socket inode, not a pathname pointing to a potentially restarted
    # daemon. A Unix socket hard link cannot point to its replacement listener.
    original = runtime / "pipewire-0"
    pin = root / "pipewire-0"
    inode = owned_socket(original)
    os.link(original, pin, follow_symlinks=False)
    if owned_socket(pin) != inode:
        raise RuntimeError("PipeWire socket changed during selection")
    pid, uid = peer(pin)
    if uid != os.getuid() or pid <= 1 or not os.path.samefile(f"/proc/{pid}/exe", PIPEWIRE):
        raise RuntimeError("The selected graph is not this user's PipeWire daemon")
    pidfd = os.pidfd_open(pid)
    try:
        if peer(pin) != (pid,uid) or owned_socket(original) != inode:
            raise RuntimeError("PipeWire owner changed during selection")
        yield pidfd
    finally:
        os.close(pidfd)


def selected_sink(env, name: str, serial: int) -> None:
    if not 0 < serial < (1 << 64):
        raise RuntimeError("Expected an exact positive PipeWire object.serial")
    report = subprocess.run([PW_DUMP], env=env, capture_output=True,
                            timeout=3, check=True)
    if len(report.stdout) > 8 * 1024 * 1024:
        raise RuntimeError("PipeWire inventory exceeds the owner limit")
    matches = []
    for entry in json.loads(report.stdout):
        if entry.get("type") != "PipeWire:Interface:Node":
            continue
        props = (entry.get("info") or {}).get("props") or {}
        if props.get("media.class") == "Audio/Sink" and props.get("node.name") == name:
            matches.append(props.get("object.serial"))
    if len(matches) != 1 or type(matches[0]) is not int or matches[0] != serial:
        raise RuntimeError("Selected PipeWire output is missing, ambiguous or changed")


@contextmanager
def owner_socket(destination: Path):
    prepare_directory(destination)
    fd = os.open(destination.with_suffix(".lock"), os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_mode & 0o077:
            raise RuntimeError("Invalid dedicated owner lock")
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        # Do not replace an existing socket or process, even if another app
        # claims it is stale. The normal shared controller is a distinct path.
        if os.path.lexists(destination):
            raise RuntimeError("Dedicated owner socket is already present; not replacing it")
        yield
    finally:
        os.close(fd)


def exited(pidfd: int) -> bool:
    return bool(select.select([pidfd], [], [], 0)[0])


def run(music: Path, name: str, serial: int, guarded_radio=False) -> None:
    if music.resolve(strict=True) in (Path("/"), Path.home().resolve(strict=True)):
        raise RuntimeError("Choose a music subfolder, not the whole home directory")
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    info = runtime.lstat()
    if (runtime.resolve(strict=True) != runtime or not stat.S_ISDIR(info.st_mode)
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise RuntimeError("Expected an absolute private XDG_RUNTIME_DIR")
    destination = default_socket().with_name("owned-hifi.sock")
    with owner_socket(destination), tempfile.TemporaryDirectory(prefix="owned-hifi-", dir=runtime) as temp:
        root = Path(temp)
        (root / "playlists").mkdir()
        config = root / CONFIG_NAME
        config.write_text(dedicated_config(root, target=name, music=music), encoding="utf-8")
        config.chmod(0o600)
        base = {"PATH": "/usr/bin", "HOME": str(root), "XDG_RUNTIME_DIR": str(runtime),
                "PIPEWIRE_RUNTIME_DIR": str(root), "PIPEWIRE_REMOTE": "pipewire-0",
                "LC_ALL": "C.UTF-8"}
        with pin_graph(runtime, root) as pidfd:
            selected_sink(base, name, serial)
            mpd = subprocess.Popen([str(MPD), "--no-daemon", str(config)],
                env=strict_mpd_env(root, serial, base), stdin=subprocess.DEVNULL)
            relay = RadioStreamRelay() if guarded_radio else None
            try:
                for _ in range(100):
                    if exited(pidfd) or mpd.poll() is not None:
                        raise RuntimeError("Dedicated daemon or PipeWire stopped")
                    if (root / SOCKET_NAME).is_socket():
                        break
                    time.sleep(0.03)
                else:
                    raise RuntimeError("Dedicated MPD did not start")
                gain = DedicatedHifiGain(root, mpd, target=name, music=music)
                backend = OwnedMpdBackend(gain, guarded_radio)
                backend.command("update")  # indexes only the explicitly selected local directory
                with HiFiServer(str(destination),
                                OwnedLocalController(backend=backend, dedicated_gain=gain, radio_relay=relay)) as server:
                    os.chmod(destination, 0o600)
                    identity = owned_socket(destination)
                    server.timeout = 0.20
                    print("HI-FI DEDICATED OWNER // READY // " + ("GUARDED DECK RADIO" if relay else "LOCAL ONLY"), flush=True)
                    print(f"HI-FI OWNER PEER {os.getpid()}:{birth_ticks(os.getpid())}", flush=True)
                    try:
                        while not exited(pidfd) and mpd.poll() is None:
                            server.handle_request()
                    finally:
                        try:
                            if owned_socket(destination) == identity:
                                destination.unlink()
                        except FileNotFoundError:
                            pass
            finally:
                if relay is not None:
                    relay.close()
                if mpd.poll() is None:
                    mpd.terminate()
                    try:
                        mpd.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        mpd.kill()
                        mpd.wait()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", action="store_true", help="Explicitly run the separate local owner")
    parser.add_argument("--guarded-deck-radio", action="store_true",
                        help="Opt in to Deck Radio and the exact built-in preset through the guarded relay")
    parser.add_argument("--music-directory", type=Path, required=True)
    parser.add_argument("--sink-node", required=True, help="Exact current PipeWire output node.name")
    parser.add_argument("--sink-serial", type=int, required=True, help="Exact current PipeWire output object.serial")
    args = parser.parse_args()
    if not args.run:
        parser.error("requires explicit --run; does not start with the shell")
    os.umask(0o077)
    def stop(_signal, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        run(args.music_directory, args.sink_node, args.sink_serial, args.guarded_deck_radio)
    except KeyboardInterrupt:
        return 0
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print("HI-FI DEDICATED OWNER // " + str(exc), flush=True)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
