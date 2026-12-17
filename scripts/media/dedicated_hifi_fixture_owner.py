#!/usr/bin/env python3
"""Native qualification of the default-off, local-only dedicated Hi-Fi route.

This deliberately cannot launch on the normal desktop. Future deployment must
choose a verified route and its loss policy before lifting the fixture guard.
"""
from pathlib import Path
import argparse
import json
import os
import re
import signal
import socket
import subprocess
import tempfile
import time
import wave

from dedicated_hifi_gain import (CONFIG_NAME, OUTPUT_NAME, SOCKET_NAME,
                                 DedicatedHifiGain, HifiGainError, dedicated_config)
from headless_mpd import MediaBackendError, MpdBackend
from media_controller import MediaController
from media_controller_server import HiFiServer, default_socket, prepare_directory


class OwnedMpdBackend(MpdBackend):
    def __init__(self, gain):
        self.gain = gain
        self.timeout = 1.0

    def connect(self):
        try:
            return self.gain.connect_owned()
        except (HifiGainError, OSError):
            raise MediaBackendError("BACKEND_OFFLINE", "Dedicated Hi-Fi owner unavailable") from None

    required_kinds = ("mpd-local-track",)


class OwnedLocalController(MediaController):
    def dispatch(self, op, args=None):
        args = {} if args is None else args
        if not isinstance(args, dict):
            raise MediaBackendError("INVALID_REQUEST", "Expected object")
        ref = args.get("ref") or {}
        if (not isinstance(ref, dict)
                or ref.get("source", "local-mpd") != "local-mpd"
                or args.get("source", "local-mpd") != "local-mpd"
                or args.get("client", "default") != "default"
                or op in ("audio_evidence", "list")):
            raise MediaBackendError("UNSUPPORTED", "Dedicated Hi-Fi profile is local playback only")
        if op == "sources":
            return {"sources": [self.sources["local-mpd"].describe()]}
        return super().dispatch(op, args)


def fixture_environment(target):
    if (os.path.exists("/dev/snd") or socket.if_nameindex() != [(1, "lo")]
            or not re.fullmatch(r"hifi-fixture-[A-Za-z0-9-]{1,40}", target)):
        raise SystemExit("Requires a hardware-free isolated graph and explicit synthetic sink")
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR", ""))
    if (runtime.parent != Path("/tmp") or not runtime.name.startswith("hifi-native.")
            or os.environ.get("PIPEWIRE_REMOTE") != "pipewire-0"
            or not (runtime / "pipewire-0").is_socket()):
        raise SystemExit("Requires the disposable private PipeWire namespace")
    return runtime


def synthetic_library(root):
    (root / "music").mkdir()
    (root / "playlists").mkdir()
    with wave.open(str(root / "music" / "fictional-silence.wav"), "wb") as track:
        track.setparams((2, 2, 44100, 0, "NONE", "not compressed"))
        track.writeframes(bytes(2 * 2 * 44100 * 25))


def prepare_mpd(owner, proc):
    for _ in range(100):
        if (owner / SOCKET_NAME).is_socket():
            break
        if proc.poll() is not None:
            raise RuntimeError("Dedicated MPD failed to start")
        time.sleep(0.03)
    else:
        raise RuntimeError("Dedicated MPD timed out")
    # The native caller talks only to the real, verified owned instance.
    return None


def private_sink_serial(target):
    # On a single private graph, immutable object.serial survives numeric node-ID
    # recycling. If the target disappears immediately afterward the daemon's
    # pre-link rules below prohibit using a different target.
    result = subprocess.run(["/usr/bin/pw-dump"], check=True, capture_output=True,
                            timeout=3)
    if len(result.stdout) > 1024 * 1024:
        raise RuntimeError("Oversized private graph inventory")
    graph = json.loads(result.stdout)
    matches = []
    for entry in graph:
        if entry.get("type") != "PipeWire:Interface:Node":
            continue
        props = (entry.get("info") or {}).get("props") or {}
        if props.get("node.name") == target and props.get("media.class") == "Audio/Sink":
            serial = props.get("object.serial")
            if type(serial) is int and 0 < serial < (1 << 64):
                matches.append(serial)
            else:
                raise RuntimeError("Synthetic sink does not advertise a valid serial")
    if len(matches) != 1:
        raise RuntimeError("Synthetic sink must have one immutable identity")
    return matches[0]


def private_mpd_env(root, serial):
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
    env = {key: value for key, value in os.environ.items()
           if not key.startswith("PIPEWIRE_CONFIG_") and key != "PIPEWIRE_PROPS"}
    env["XDG_CONFIG_HOME"] = str(config_home)
    return env


def run(runtime, target):
    destination = default_socket().with_name("owned-hifi.sock")
    prepare_directory(destination)
    if destination.exists() or destination.is_symlink():
        raise SystemExit("Dedicated controller socket already exists")
    with tempfile.TemporaryDirectory(prefix="owned-deck-", dir=runtime) as temp:
        root = Path(temp)
        synthetic_library(root)
        config = root / CONFIG_NAME
        config.write_text(dedicated_config(root, target=target), encoding="utf-8")
        config.chmod(0o600)
        serial = private_sink_serial(target)
        with subprocess.Popen(["/usr/bin/mpd", "--no-daemon", str(config)],
                              env=private_mpd_env(root, serial),
                              stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL) as mpd:
            try:
                prepare_mpd(root, mpd)
                gain = DedicatedHifiGain(root, mpd, target=target)
                backend = OwnedMpdBackend(gain)
                backend.command("update")
                for _ in range(100):
                    if "updating_db:" not in "\n".join(backend.command("status")):
                        break
                    time.sleep(0.03)
                else:
                    raise RuntimeError("Synthetic library update timed out")
                with HiFiServer(str(destination),
                                OwnedLocalController(backend=backend, dedicated_gain=gain)) as server:
                    inode = destination.stat().st_ino
                    try:
                        server.serve_forever()
                    finally:
                        if destination.exists() and destination.stat().st_ino == inode:
                            destination.unlink()
            finally:
                if mpd.poll() is None:
                    mpd.terminate()
                    try:
                        mpd.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        mpd.kill()
                        mpd.wait()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--isolated-fixture", action="store_true")
    parser.add_argument("--target", required=True)
    args = parser.parse_args()
    if not args.isolated_fixture:
        raise SystemExit("Standalone qualification only; no normal desktop activation")
    runtime = fixture_environment(args.target)
    def stop(_signal, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    try:
        run(runtime,args.target)
    except KeyboardInterrupt:
        return


if __name__ == "__main__":
    main()
