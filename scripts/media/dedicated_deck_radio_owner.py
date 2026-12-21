#!/usr/bin/env python3
"""Explicit, separate Hi-Fi Radio player, separate from Library, Weather and the default player."""
from __future__ import annotations

import argparse
from contextlib import nullcontext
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
from hifi_internet_lease import current as current_internet_grant
from media_controller import MediaController
from media_controller_server import HiFiServer, default_socket
from radio_stream_relay import RadioStreamRelay
from radio_browser_catalog import RadioBrowserCatalogSource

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
        "radio_deck_out": ("action", "ticket", "socket", "send", "strip"),
        "hifi_gain_set": ("epoch", "percent"),
    }
    mutations = frozenset(("select", "load", "play", "pause", "stop"))

    def __init__(self, backend, gain, relay, patch=None, *, internet_permission=None):
        super().__init__(backend=backend, dedicated_gain=gain, radio_relay=relay)
        self.radio_patch = patch
        self.internet_permission = internet_permission
        if internet_permission is not None:
            self.sources[SOURCE]=RadioBrowserCatalogSource(relay=relay,permission=internet_permission)
        self.play_grant = None

    def tick_internet(self):
        if self.internet_permission is None or self.play_grant is None:
            return
        if self.internet_permission() == self.play_grant:
            return
        self.play_grant = None
        if self.owned_active is not None:
            try:
                # Stop only this controller's observed exact radio cue.
                # Relay revocation separately interrupts the source socket.
                super().dispatch("stop", {})
            except (OSError, EOFError, MediaBackendError):
                pass


    def dispatch(self, op, args=None):
        allowed = self.fields.get(op) if isinstance(op, str) else None
        args = {} if args is None else args
        if allowed is None or not isinstance(args, dict) or set(args) - set(allowed):
            raise MediaBackendError("UNSUPPORTED", "Only the private Hi-Fi Radio route is admitted")
        args = dict(args)
        self.tick_internet()
        if self.internet_permission is not None and op in ("search", "inspect", "select", "load", "play"):
            grant=self.internet_permission()
            if grant is None:
                raise MediaBackendError("HIFI_INTERNET_OFF", "Raise the docked Hi-Fi antenna")
        else:
            grant=None
        if op == "radio_deck_out":
            if self.radio_patch is None:
                raise MediaBackendError("PATCH_UNAVAILABLE", "Radio is not in explicit PX-6 Deck Out mode")
            try:
                return self.radio_patch.exchange(args)
            except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
                raise MediaBackendError("PATCH_UNAVAILABLE", str(error)) from error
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
            cue = self.loaded.get("cueUri") or (self._radio_stage or {}).get("cue", {}).get("cueUri")
            if grant and cue and not self.backends["mpd"].radio_relay.may_deliver(cue):
                raise MediaBackendError("HIFI_RADIO_RELOAD", "Antenna was lowered; load this station again")
        if op == "sources":
            return {"sources": [self.sources[SOURCE].describe()]}
        if op == "search":
            args["source"] = SOURCE
        if op == "load":
            args["autoplay"] = False
        previous = self.owned_active
        if op=="play" and grant is not None:
            # Record the requesting generation before the backend can block
            # or return an uncertain PLAY. Never adopt a later antenna grant.
            self.play_grant=grant
        result = super().dispatch(op, args)
        if grant is not None and self.internet_permission() != grant:
            self.tick_internet()
            raise MediaBackendError("HIFI_INTERNET_OFF", "Hi-Fi internet was withdrawn")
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


def run(name: str, serial: int, px6_deck_out=False) -> None:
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
        base = {"PATH": "/usr/bin", "HOME": str(root), "XDG_RUNTIME_DIR": str(runtime),
                "PIPEWIRE_RUNTIME_DIR": str(root), "PIPEWIRE_REMOTE": "pipewire-0",
                "LC_ALL": "C.UTF-8"}
        if px6_deck_out:
            from hifi_radio_patch import RadioPatch, RADIO_DECK_OUT
            from hifi_deck_out import Graph, deck_bus, serial as graph_serial
        with pin_graph(runtime, root) as pidfd, (deck_bus(Graph(base), bus_name=RADIO_DECK_OUT)
                if px6_deck_out else nullcontext()) as provision:
            if provision:
                name, serial = RADIO_DECK_OUT, graph_serial(provision[0])
            config.write_text(dedicated_config(root, target=name, output_name=DECK_RADIO_OUTPUT_NAME), encoding="utf-8")
            config.chmod(0o600)
            selected_sink(base, name, serial)
            mpd = subprocess.Popen([str(MPD), "--no-daemon", str(config)],
                env=strict_mpd_env(root, serial, base, output_name=DECK_RADIO_OUTPUT_NAME),
                stdin=subprocess.DEVNULL)
            relay = route = None
            try:
                if provision:
                    route = RadioPatch(Graph(base), *provision, mpd, runtime=runtime)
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
                permit = lambda: current_internet_grant(runtime)
                relay = RadioStreamRelay(retry=True, permission=permit)
                controller=DeckRadioController(backend,gain,relay,route,internet_permission=permit)
                with DeckRadioServer(str(destination), controller) as server:
                    os.chmod(destination, 0o600)
                    identity = owned_socket(destination)
                    server.timeout = 0.20
                    print(f"HI-FI RADIO OWNER PEER {os.getpid()}:{birth_ticks(os.getpid())}", flush=True)
                    try:
                        while not exited(pidfd) and mpd.poll() is None:
                            server.handle_request()
                            controller.tick_internet()
                            if route:
                                route.tick()
                    finally:
                        try:
                            if owned_socket(destination) == identity:
                                destination.unlink()
                        except FileNotFoundError:
                            pass
            finally:
                if route is not None:
                    route.unpatch()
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
    parser.add_argument("--sink-node")
    parser.add_argument("--sink-serial", type=int)
    parser.add_argument("--px6-deck-out", action="store_true")
    args = parser.parse_args()
    if (not args.run or (args.px6_deck_out and (args.sink_node or args.sink_serial is not None))
            or (not args.px6_deck_out and (not args.sink_node or args.sink_serial is None))):
        parser.error("Choose an exact ordinary output or opt in to PX-6 Deck Out")
    os.umask(0o077)

    def stop(_signal, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        run(args.sink_node, args.sink_serial, args.px6_deck_out)
    except KeyboardInterrupt:
        return 0
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print("HI-FI RADIO OWNER // " + str(exc), flush=True)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
