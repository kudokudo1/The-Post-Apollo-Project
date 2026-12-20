#!/usr/bin/env python3
"""Explicit, separate Weather Radio player; never starts from shell or opens a UI."""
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
    CONFIG_NAME, MPD, SOCKET_NAME, WEATHER_OUTPUT_NAME, DedicatedHifiGain, dedicated_config,
)
from dedicated_hifi_owner import (
    OwnedMpdBackend, exited, owned_socket, owner_socket, pin_graph, selected_sink, strict_mpd_env,
)
from headless_mpd import MediaBackendError
from hifi_owner_identity import birth_ticks
from media_controller import MediaController
from media_controller_cli import send
from media_controller_server import HiFiServer, default_socket
from radio_stream_relay import RadioStreamRelay

CLIENT = "weather-radio"
SOURCE = "radio-browser"
SOCKET_BASENAME = "owned-weather-radio.sock"


def endpoint() -> Path:
    return default_socket().with_name(SOCKET_BASENAME)


def send_weather(op, fields, *, owner_peer):
    """Only a caller holding the explicit Weather owner's peer can use this route."""
    if not isinstance(owner_peer, str) or not owner_peer:
        raise ValueError("Weather Radio requires a verified owner peer")
    if not isinstance(fields, dict) or "client" in fields:
        raise ValueError("Unsupported Weather Radio command envelope")
    return send(endpoint(), op, {**fields, "client": CLIENT}, owner_peer=owner_peer)


class WeatherRadioController(MediaController):
    # Reject unknown/public escape hatches such as queue_add, next, autoplay,
    # source URLs, alternate paths, local library, and master/sink gain.
    fields = {
        "health": set(), "sources": set(), "snapshot": set(),
        "search": {"query", "cursor", "source"},
        "inspect": {"ref"}, "select": {"ref", "expectedController"},
        "load": {"ref", "expectedController"},
        "play": {"expectedLoaded", "expectedController"},
        "pause": {"expectedController", "expectedCurrent"},
        "stop": {"expectedController", "expectedCurrent"},
        "weather_gain_read": set(), "weather_gain_set": {"epoch", "percent"},
    }
    guarded = frozenset(("select", "load", "play", "pause", "stop"))

    def __init__(self, backend, gain, relay, patch=None):
        super().__init__(backend=backend, dedicated_gain=gain, radio_relay=relay)
        self.patch = patch

    def dispatch(self, op, args=None):
        if op == "weather_deck_out":
            if (self.patch is None or not isinstance(args, dict) or args.get("client") != CLIENT):
                raise MediaBackendError("PATCH_UNAVAILABLE", "Start a fresh Weather WX patch owner explicitly")
            try:
                return self.patch.exchange({key: value for key, value in args.items() if key != "client"})
            except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
                raise MediaBackendError("PATCH_UNAVAILABLE", str(error)) from error
        allowed = self.fields.get(op) if isinstance(op, str) else None
        if (allowed is None or not isinstance(args, dict) or args.get("client") != CLIENT
                or set(args) - {"client"} - allowed):
            raise MediaBackendError("UNSUPPORTED", "Only the restricted Weather Radio route is admitted")
        args = {key: value for key, value in args.items() if key != "client"}
        if args.get("source", SOURCE) != SOURCE:
            raise MediaBackendError("UNSUPPORTED", "Weather Radio accepts directory stations only")
        if op in ("inspect", "select") or "ref" in args:
            self._require_station(args.get("ref"))
        if op in self.guarded:
            stamp = args.get("expectedController")
            if (not isinstance(stamp, dict) or set(stamp) != {"ownerEpoch", "generation"}
                    or stamp["ownerEpoch"] != self.owner_epoch
                    or type(stamp["generation"]) is not int or stamp["generation"] != self.generation):
                raise MediaBackendError("STALE_CONTROLLER", "Refresh the exact Weather Radio owner first")
            if op in ("pause", "stop"):
                # Deck control carries the exact already-observed Weather
                # queue item. The older Weather screen still uses the
                # controller-owned-current check below without an envelope.
                if "expectedCurrent" in args:
                    target = args.pop("expectedCurrent")
                    if (not isinstance(target, dict) or set(target) != {"queueId", "ref"}
                            or not self.owned_active or target["queueId"] != self.owned_active_id
                            or target["ref"] != self.owned_active.get("ref")):
                        raise MediaBackendError("RADIO_CURRENT_CHANGED", "Weather playing item changed")
                    self._require_station(target["ref"])
                args.pop("expectedController")
        if op == "play":
            target = args.get("expectedLoaded")
            key = "stageId" if self.loaded and self.loaded.get("stageId") else "queueId"
            if (not isinstance(target, dict) or set(target) != {key, "ref"}
                    or not self.loaded or not self.loaded.get(key)
                    or target[key] != self.loaded[key] or target["ref"] != self.loaded["ref"]):
                raise MediaBackendError("RADIO_STAGE_CHANGED", "Play needs the exact Weather station target")
            self._require_station(target["ref"])
        if op == "sources":
            return {"sources": [self.sources[SOURCE].describe()]}
        if op == "search":
            args["source"] = SOURCE
        if op == "load":
            # The private owner has a single catalog identity internally;
            # this reuse never accesses the normal shared client or daemon.
            args["autoplay"] = False
        translation = {"weather_gain_read": "hifi_gain_read", "weather_gain_set": "hifi_gain_set"}
        result = super().dispatch(translation.get(op, op), args)
        if op in translation and isinstance(self.dedicated_gain, DedicatedHifiGain):
            # Read-only stream identity for the meter, never control authority.
            child = self.dedicated_gain.process
            if child.poll() is None:
                try:
                    ticks = birth_ticks(child.pid)
                    if child.poll() is None:
                        result["playbackPeer"] = f"{child.pid}:{ticks}"
                except (OSError, RuntimeError):
                    pass
        if op == "snapshot":
            result["sources"] = [self.sources[SOURCE].describe()]
            result["playbackOwner"] = CLIENT
        # Never return the guarded loopback relay capability or a raw stream
        # location. The owner and its selected station refs are sufficient.
        loaded = result.get("loaded")
        if isinstance(loaded, dict):
            result["loaded"] = {key: val for key, val in loaded.items() if key != "cueUri"}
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
            raise MediaBackendError("UNSUPPORTED", "Weather Radio accepts directory stations only")


class WeatherServer(HiFiServer):
    def get_request(self):
        client, address = super().get_request()
        client.settimeout(2.0)
        return client, address


def run(name: str | None, serial: int | None, wx_patch=False) -> None:
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    info = runtime.lstat()
    if (runtime.resolve(strict=True) != runtime or not stat.S_ISDIR(info.st_mode)
            or info.st_uid != os.getuid() or info.st_mode & 0o077):
        raise RuntimeError("Expected an absolute private XDG_RUNTIME_DIR")
    destination = endpoint()
    with owner_socket(destination), tempfile.TemporaryDirectory(
            prefix="owned-weather-radio-", dir=runtime) as temp:
        root = Path(temp)
        (root / "music").mkdir()
        (root / "playlists").mkdir()
        config = root / CONFIG_NAME
        base = {"PATH": "/usr/bin", "HOME": str(root), "XDG_RUNTIME_DIR": str(runtime),
                "PIPEWIRE_RUNTIME_DIR": str(root), "PIPEWIRE_REMOTE": "pipewire-0",
                "LC_ALL": "C.UTF-8"}
        if wx_patch:
            from hifi_weather_patch import WeatherPatch, WX_DECK_OUT
            from hifi_deck_out import Graph, deck_bus, serial as graph_serial
        with pin_graph(runtime, root) as pidfd, (deck_bus(Graph(base), bus_name=WX_DECK_OUT)
                if wx_patch else nullcontext()) as provision:
            if provision:
                name, serial = WX_DECK_OUT, graph_serial(provision[0])
            config.write_text(dedicated_config(root, target=name, output_name=WEATHER_OUTPUT_NAME), encoding="utf-8")
            config.chmod(0o600)
            selected_sink(base, name, serial)
            mpd = subprocess.Popen([str(MPD), "--no-daemon", str(config)],
                env=strict_mpd_env(root, serial, base, output_name=WEATHER_OUTPUT_NAME),
                stdin=subprocess.DEVNULL)
            relay = route = None
            try:
                if provision:
                    route = WeatherPatch(Graph(base), *provision, mpd, runtime=runtime)
                for _ in range(100):
                    if exited(pidfd) or mpd.poll() is not None:
                        raise RuntimeError("Weather Radio player or PipeWire stopped")
                    if (root / SOCKET_NAME).is_socket():
                        break
                    time.sleep(0.03)
                else:
                    raise RuntimeError("Weather Radio player did not start")
                gain = DedicatedHifiGain(root, mpd, target=name, output_name=WEATHER_OUTPUT_NAME)
                backend = OwnedMpdBackend(gain, guarded_radio=True)
                relay = RadioStreamRelay()
                with WeatherServer(str(destination), WeatherRadioController(backend, gain, relay, route)) as server:
                    os.chmod(destination, 0o600)
                    identity = owned_socket(destination)
                    server.timeout = 0.20
                    print(f"WEATHER RADIO OWNER PEER {os.getpid()}:{birth_ticks(os.getpid())}", flush=True)
                    try:
                        while not exited(pidfd) and mpd.poll() is None:
                            server.handle_request()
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
    parser.add_argument("--run", action="store_true", help="Explicit start; never enables Weather UI")
    parser.add_argument("--sink-node")
    parser.add_argument("--sink-serial", type=int)
    parser.add_argument("--px6-wx", action="store_true")
    args = parser.parse_args()
    if (not args.run or (args.px6_wx and (args.sink_node is not None or args.sink_serial is not None))
            or (not args.px6_wx and (args.sink_node is None or args.sink_serial is None))):
        parser.error("requires explicit --run and either --px6-wx or an exact user-selected output")
    os.umask(0o077)

    def stop(_signal, _frame):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        run(args.sink_node, args.sink_serial, args.px6_wx)
    except KeyboardInterrupt:
        return 0
    except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print("WEATHER RADIO OWNER // " + str(exc), flush=True)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
