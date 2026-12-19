#!/usr/bin/env python3
"""Explicit, separate Hi-Fi Radio player, separate from Library, Weather and the default player."""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import signal
import stat
import subprocess
import tempfile
import time

from dedicated_hifi_gain import (
    CONFIG_NAME, MPD, SOCKET_NAME, DECK_RADIO_OUTPUT_NAME, DedicatedHifiGain, dedicated_config,
)
from dedicated_hifi_owner import (
    OwnedMpdBackend, exited, owned_socket, owner_socket, pin_graph, selected_sink, strict_mpd_env,
)
from headless_mpd import MediaBackendError
from hifi_owner_identity import birth_ticks
from media_controller import MediaController
from media_controller_server import HiFiServer, default_socket
from radio_stream_relay import RadioStreamRelay

SOURCE = "radio-browser"
SOCKET_BASENAME = "owned-deck-radio.sock"


def endpoint() -> Path:
    return default_socket().with_name(SOCKET_BASENAME)


class DeckRadioMpdBackend(OwnedMpdBackend):
    required_kinds = ("mpd-guarded-radio",)

    def play_id(self, song_id: str) -> None:
        if not song_id.isdecimal():
            raise MediaBackendError("INVALID_ARGUMENT", "Invalid MPD queue ID")
        # This private player is a tuner, not a playlist. MPD can otherwise
        # advance to a later relay when the verified station runs out of audio.
        # Pin single mode before each explicit PLAY, not while observing.
        self.command("single", "1")
        super().play_id(song_id)


class DeckRadioController(MediaController):
    """A directory-only owner; only exact staged PLAY can cue private MPD."""
    fields = {
        "health": (), "sources": (), "snapshot": (),
        "search": ("query", "source", "cursor", "expectedController"),
        "inspect": ("ref", "expectedController"),
        "select": ("ref", "expectedController"),
        "load": ("ref", "autoplay", "favorite", "expectedController"),
        "play": ("expectedLoaded", "expectedController"),
        "pause": ("expectedController",),
        "stop": ("expectedController",),
        "hifi_gain_read": (),
        "hifi_gain_set": ("epoch", "percent"),
    }
    mutations = frozenset(("select", "load", "play", "pause", "stop"))

    def __init__(self, backend, gain, relay):
        super().__init__(backend=backend, dedicated_gain=gain, radio_relay=relay)

    def dispatch(self, op, args=None):
        allowed = self.fields.get(op) if isinstance(op, str) else None
        args = {} if args is None else args
        if allowed is None or not isinstance(args, dict) or set(args) - set(allowed):
            raise MediaBackendError("UNSUPPORTED", "Only the private Hi-Fi Radio route is admitted")
        args = dict(args)
        if args.get("source", SOURCE) != SOURCE or args.get("autoplay", False) is not False:
            raise MediaBackendError("UNSUPPORTED", "Hi-Fi Radio accepts directory stations without autoplay")
        if "ref" in args or op in ("inspect", "select"):
            self._require_station(args.get("ref"))
        if op in self.mutations:
            stamp = args.get("expectedController")
            if (not isinstance(stamp, dict) or set(stamp) != {"ownerEpoch", "generation"}
                    or stamp["ownerEpoch"] != self.owner_epoch
                    or type(stamp["generation"]) is not int or stamp["generation"] != self.generation):
                raise MediaBackendError("STALE_CONTROLLER", "Refresh the exact Hi-Fi Radio owner first")
            # Core already validates this stamp for select/load/play. It
            # admits pause/stop only against the same observed owned queue.
            if op in ("pause", "stop"):
                args.pop("expectedController")
        if op == "play":
            expected = args.get("expectedLoaded")
            key = "stageId" if self.loaded and self.loaded.get("stageId") else "queueId"
            if (not isinstance(expected, dict) or set(expected) != {key, "ref"}
                    or not self.loaded or not self.loaded.get(key)
                    or expected[key] != self.loaded[key] or expected["ref"] != self.loaded["ref"]):
                raise MediaBackendError("RADIO_STAGE_CHANGED", "Play needs the exact Hi-Fi Radio station")
            self._require_station(expected["ref"])
        if op == "sources":
            return {"sources": [self.sources[SOURCE].describe()]}
        if op == "search":
            args["source"] = SOURCE
        if op == "load":
            args["autoplay"] = False
        previous = self.owned_active
        result = super().dispatch(op, args)
        # Explicit Stop or verified station handoff disarms the earlier local
        # HTTP reader. Merely browsing, selecting or staging does not stop it.
        if previous and (op == "stop" or (op == "play" and self.owned_active
                                        and previous.get("queueId") != self.owned_active.get("queueId"))):
            cancel = getattr(self.backends["mpd"].radio_relay, "cancel_delivery", None)
            if callable(cancel):
                cancel(previous.get("cueUri"))
        if op == "snapshot":
            result["sources"] = [self.sources[SOURCE].describe()]
        loaded = result.get("loaded")
        if isinstance(loaded, dict):
            result["loaded"] = {key: value for key, value in loaded.items() if key != "cueUri"}
        session = result.get("session")
        if isinstance(session, dict) and isinstance(session.get("current"), dict):
            current = session["current"]
            owned = self.owned_active if session.get("ownedByController") else None
            result["session"] = {**session, "current": {
                "queueId": current.get("queueId"), "ref": owned.get("ref") if owned else None,
            }}
        return result

    def _require_station(self, value):
        ref = self._media_ref(value)
        if ref["source"] != SOURCE or ref["kind"] != "station":
            raise MediaBackendError("UNSUPPORTED", "Hi-Fi Radio accepts directory stations only")


class DeckRadioServer(HiFiServer):
    def get_request(self):
        client, address = super().get_request()
        client.settimeout(2.0)
        return client, address


def run(name: str, serial: int) -> None:
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    info = runtime.lstat()
    if (runtime.resolve(strict=True) != runtime or not stat.S_ISDIR(info.st_mode)
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise RuntimeError("Expected an absolute private XDG_RUNTIME_DIR")
    destination = endpoint()
    with owner_socket(destination), tempfile.TemporaryDirectory(
            prefix="owned-deck-radio-", dir=runtime) as temp:
        root = Path(temp)
        (root / "music").mkdir()
        (root / "playlists").mkdir()
        config = root / CONFIG_NAME
        config.write_text(dedicated_config(root, target=name, output_name=DECK_RADIO_OUTPUT_NAME), encoding="utf-8")
        config.chmod(0o600)
        base = {"PATH": "/usr/bin", "HOME": str(root), "XDG_RUNTIME_DIR": str(runtime),
                "PIPEWIRE_RUNTIME_DIR": str(root), "PIPEWIRE_REMOTE": "pipewire-0",
                "LC_ALL": "C.UTF-8"}
        with pin_graph(runtime, root) as pidfd:
            selected_sink(base, name, serial)
            mpd = subprocess.Popen([str(MPD), "--no-daemon", str(config)],
                env=strict_mpd_env(root, serial, base, output_name=DECK_RADIO_OUTPUT_NAME),
                stdin=subprocess.DEVNULL)
            relay = None
            try:
                for _ in range(100):
                    if exited(pidfd) or mpd.poll() is not None:
                        raise RuntimeError("Hi-Fi Radio player or PipeWire stopped")
                    if (root / SOCKET_NAME).is_socket():
                        break
                    time.sleep(0.03)
                else:
                    raise RuntimeError("Hi-Fi Radio player did not start")
                gain = DedicatedHifiGain(root, mpd, target=name, output_name=DECK_RADIO_OUTPUT_NAME)
                backend = DeckRadioMpdBackend(gain)
                relay = RadioStreamRelay(retry=True)
                with DeckRadioServer(str(destination), DeckRadioController(backend, gain, relay)) as server:
                    os.chmod(destination, 0o600)
                    identity = owned_socket(destination)
                    server.timeout = 0.20
                    print(f"HI-FI RADIO OWNER PEER {os.getpid()}:{birth_ticks(os.getpid())}", flush=True)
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
    parser.add_argument("--run", action="store_true", help="Explicit start; never enables Hi-Fi Radio UI")
    parser.add_argument("--sink-node", required=True)
    parser.add_argument("--sink-serial", type=int, required=True)
    args = parser.parse_args()
    if not args.run:
        parser.error("requires explicit --run with an exact user-selected output")
    os.umask(0o077)

    def stop(_signal, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        run(args.sink_node, args.sink_serial)
    except KeyboardInterrupt:
        return 0
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print("HI-FI RADIO OWNER // " + str(exc), flush=True)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
