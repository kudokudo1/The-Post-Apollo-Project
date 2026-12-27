#!/usr/bin/env python3
"""Opt-in foreground PX-6 routing. No default-device writes or live auto-start."""
from __future__ import annotations

import argparse
from contextlib import ExitStack, contextmanager
import fcntl
import json
import os
from pathlib import Path
import signal
import stat
import subprocess
import time

from media_deck_patch import links, ports, props
from px6_speaker_mix import SpeakerMix, STRIPS, node, signature
from px6_source_assignment import plan_source_assignments

LIVE_PREFIX = "post-apollo-px6-"
NODE = "PipeWire:Interface:Node"


class UserGraph:
    prefix = LIVE_PREFIX
    fixture = False

    def __init__(self):
        self.runtime = Path("/run/user") / str(os.getuid())
        if (os.getuid() == 0 or os.environ.get("XDG_RUNTIME_DIR") != str(self.runtime)
                or os.environ.get("PIPEWIRE_RUNTIME_DIR", str(self.runtime)) != str(self.runtime)
                or os.environ.get("PIPEWIRE_REMOTE", "pipewire-0") != "pipewire-0"):
            raise RuntimeError("select the current user PipeWire session")
        owner = self.runtime.stat()
        endpoint = (self.runtime / "pipewire-0").lstat()
        if (owner.st_uid != os.getuid() or stat.S_IMODE(owner.st_mode) != 0o700
                or not stat.S_ISSOCK(endpoint.st_mode) or endpoint.st_uid != os.getuid()):
            raise RuntimeError("normal user-owned PipeWire session required")
        self.directory = self.runtime / "post-apollo-px6"

    def command(self, *args):
        return subprocess.run(args, check=True, timeout=4, text=True, capture_output=True).stdout

    def graph(self):
        return json.loads(self.command("pw-dump"))

    @contextmanager
    def exclusive(self):
        self.directory.mkdir(mode=0o700, exist_ok=True)
        info = self.directory.lstat()
        if not stat.S_ISDIR(info.st_mode) or info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o700:
            raise RuntimeError("private PX-6 state directory required")
        fd = os.open(self.directory / "owner", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
        with os.fdopen(fd, "r+", encoding="utf-8") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            manifest = self.directory / "mix.json"
            if manifest.exists():
                raise RuntimeError("existing PX-6 manifest; stop the prior session before enabling")
            yield


def eligible_output(graph, item, *, fixture=False):
    p = props(item)
    if item["type"] != NODE or p.get("media.class") != "Audio/Sink" or p.get("node.virtual") is True:
        return False
    if str(p.get("node.name", "")).startswith((LIVE_PREFIX, "pa-patch-fixture-px6-")):
        return False
    if fixture:
        return True
    return any(entry.get("type") == "PipeWire:Interface:Device" and entry["id"] == p.get("device.id")
               and props(entry).get("device.api") in ("alsa", "bluez5") for entry in graph)


def exact_sink(entries, serial, *, fixture=False):
    matched = [item for item in entries if props(item).get("object.serial") == serial
               and eligible_output(entries, item, fixture=fixture)]
    if len(matched) != 1:
        raise ValueError("the selected speaker is unavailable or is not a hardware audio output")
    return matched[0]


class SpeakerOutput:
    def __init__(self, mix, serial):
        self.mix = mix
        self.serial = serial
        self.dest = None
        self.process = None
        self.send_name = mix.prefix + "speaker-device-send"
        self.recv_name = mix.prefix + "speaker-device-capture"

    def __enter__(self):
        info = exact_sink(self.mix.graph(), self.serial, fixture=self.mix.session.fixture)
        self.dest = signature(info)
        self.process = subprocess.Popen([
            "pw-loopback", "-n", self.send_name, "-m", "[ FL FR ]", "-l", "20",
            "-C", str(self.mix.speaker[1]), "-P", str(self.dest[1]),
            "-i", "{ node.name=" + self.recv_name + " stream.capture.sink=true "
            "node.dont-reconnect=true node.dont-fallback=true node.passive=true }",
            "-o", "{ node.name=" + self.send_name + " node.dont-reconnect=true node.dont-fallback=true }",
        ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            deadline = time.monotonic() + 4
            while time.monotonic() < deadline:
                if self.ready():
                    return self
                time.sleep(.055)
            raise RuntimeError("stereo monitor could not reach the selected speaker")
        except BaseException:
            self.__exit__()
            raise

    def __exit__(self, *_):
        if self.process is not None:
            SpeakerMix._stop(self.process)

    def ready(self, entries=None):
        if self.process is None or self.process.poll() is not None:
            return False
        entries = self.mix.graph() if entries is None else entries
        try:
            if signature(exact_sink(entries, self.serial, fixture=self.mix.session.fixture)) != self.dest:
                return False
            speaker = node(entries, self.mix.speaker_name, "Audio/Sink")
            if signature(speaker) != self.mix.speaker or not self.mix.native_main_ready(entries):
                return False
            capture = node(entries, self.recv_name, "Stream/Input/Audio")
            stream = node(entries, self.send_name, "Stream/Output/Audio")
            monitor = ports(entries, speaker["id"], "out", monitor=True)
            recv = ports(entries, capture["id"], "in")
            send = ports(entries, stream["id"], "out")
            target = ports(entries, self.dest[0], "in")
        except (ValueError, RuntimeError):
            return False
        edges = tuple(links(entries).values())
        return ({pair for pair in edges if pair[1] in recv.values()}
                == {(monitor[ch], recv[ch]) for ch in ("FL", "FR")}
                and {pair for pair in edges if pair[0] in send.values()}
                == {(send[ch], target[ch]) for ch in ("FL", "FR")})


def parse_pin(raw):
    strip, sep, serial = raw.partition(":")
    if not sep or not serial.isascii() or not serial.isdecimal():
        raise argparse.ArgumentTypeError("source pin must be STRIP:SERIAL")
    return strip, serial


class PinnedSources:
    """Link only unattached selected sources; never move someone else's link."""

    def __init__(self, mix, pins):
        self.mix, self.pins = mix, tuple(pins)
        self.created = {}

    def _plan(self, entries):
        owned = [self.mix.speaker[1], *(s[1] for s in self.mix.capture.values()),
                 *(s[1] for s in self.mix.playback.values())]
        if self.mix.insert_rack is not None:owned.extend([self.mix.sum[1],*self.mix.insert_rack.owned_serials()])
        output = {}
        for source in plan_source_assignments(entries, self.pins, owned_serials=owned):
            sink = node(entries, self.mix.input_name(source.strip), "Audio/Sink")
            if signature(sink) != self.mix.capture[source.strip]:
                raise RuntimeError("PX-6 input owner changed")
            target = ports(entries, sink["id"], "in")
            output[source.serial] = tuple(zip(source.ports, (target["FL"], target["FR"])))
        return output

    def __enter__(self):
        entries = self.mix.graph()
        initial = self._plan(entries)
        prior = links(entries)
        pairs = {pair for stereo in initial.values() for pair in stereo}
        if any(a in {out for out, _ in pairs} for a, _ in prior.values()):
            raise ValueError("a pinned stream already has an output; choose the PX-6 input from that app instead")
        try:
            for a, b in sorted(pairs):
                snapshot = self.mix.graph()
                if self._plan(snapshot) != initial or any(
                        port == a for port, _ in links(snapshot).values()):
                    raise RuntimeError("source assignment changed before linking")
                self.mix.command("pw-link", str(a), str(b))
                found = {i: p for i, p in links(self.mix.graph()).items() if i not in prior and p == (a, b)}
                if len(found) != 1:
                    raise RuntimeError("could not verify the new source link")
                self.created.update(found)
            if not self.ready():
                raise RuntimeError("source route did not verify")
            return self
        except BaseException:
            self.__exit__()
            raise

    def ready(self):
        try:
            snapshot = self.mix.graph()
            desired = {pair for group in self._plan(snapshot).values() for pair in group}
            actual = links(snapshot)
            return (set(self.created.values()) == desired
                    and all(actual.get(i) == p for i, p in self.created.items())
                    and {p for p in actual.values() if p[0] in {a for a, _ in desired}} == desired)
        except (RuntimeError, ValueError):
            return False

    def __exit__(self, *_):
        for ident, pair in self.created.items():
            if links(self.mix.graph()).get(ident) == pair:
                self.mix.command("pw-link", "-d", str(ident))
        self.created.clear()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--list", action="store_true", help="show eligible speaker outputs (read-only)")
    parser.add_argument("--source", action="append", type=parse_pin, default=[],
                        help="optional explicit STRIP:SERIAL pin for an unattached playback stream")
    parser.add_argument("--output-serial", type=int, help="explicit PipeWire serial, never the default alias")
    parser.add_argument("--enable", action="store_true", help="create the mix while this process stays open")
    parser.add_argument("--legacy-dry",action="store_true",help="use original direct loopbacks without FX II processing")
    args = parser.parse_args()
    if args.list == args.enable or (args.list and args.source) or (args.enable and (args.output_serial is None or args.output_serial < 1)):
        parser.error("use --list, or --enable --output-serial SERIAL")
    session = UserGraph()
    entries = session.graph()
    if args.list:
        for item in entries:
            p = props(item)
            if eligible_output(entries, item):
                print(json.dumps({"serial": p["object.serial"], "name": p.get("node.description") or p["node.name"]}))
        return
    exact_sink(entries, args.output_serial)
    def stop(*_):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    import sys
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "media"))
    from px6_cue_control import CueControl
    from px6_fx1_control import Fx1Control
    from hifi_deck_out import Graph
    try:
        with (session.exclusive(), SpeakerMix(session=session,insert_targets=() if args.legacy_dry else STRIPS+("main",)) as mix,
              SpeakerOutput(mix, args.output_serial) as speaker, PinnedSources(mix, args.source) as inputs, ExitStack() as optional):
            mix._publish(output=str(args.output_serial))
            print("PX-6 connected. Choose a PX-6 input in each source's output settings.", flush=True)
            try:
                cue = optional.enter_context(CueControl(Graph(os.environ.copy()), mix, speaker))
            except OSError:
                cue = None  # a stale or inaccessible CUE endpoint must not affect MAIN
            try:
                fx1 = optional.enter_context(Fx1Control(mix))
            except OSError:
                fx1 = None  # optional FX must not affect the dry MAIN owner
            while inputs.ready() and all(p.poll() is None for p in mix.processes.values()):
                snapshot=session.graph()
                if not speaker.ready(snapshot):break
                if cue is not None:cue.tick()
                if fx1 is not None:fx1.tick(snapshot)
                busy=(cue is not None and cue.client is not None) or (fx1 is not None and fx1.client is not None)
                time.sleep(.25 if busy else .5)
            raise RuntimeError("an input or output route disconnected; the PX-6 session was stopped")
    except KeyboardInterrupt:
        return


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, ValueError, OSError, subprocess.SubprocessError) as error:
        raise SystemExit(f"PX-6: {error}") from error

