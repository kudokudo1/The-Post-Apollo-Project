#!/usr/bin/env python3
"""One explicit microphone into the currently owned PX-6 REC input.

No default-device use, auto-linking, saved-take mutation, or auto-unmute.
Lifetime follows the UI's stdin lease, with exact graph verification.
"""
from __future__ import annotations

import argparse
import ctypes
import json
import os
import re
import select
import signal
import stat
import subprocess
import time
from uuid import uuid4

from media_deck_patch import links, ports, props
from px6_speaker_mix import SpeakerMix, node, signature
from px6_speaker_session import UserGraph, exact_sink

NODE = "PipeWire:Interface:Node"
DEVICE = "PipeWire:Interface:Device"
PORT = "PipeWire:Interface:Port"
PREFIX = "post-apollo-px7-live-"


def serial(value):
    value = str(value)
    if not re.fullmatch(r"[1-9][0-9]{0,19}", value) or int(value) >= 1 << 64:
        raise ValueError("invalid audio device identity")
    return int(value)


def microphones(entries, *, fixture=False):
    hardware = {row["id"] for row in entries if row["type"] == DEVICE
                and props(row).get("device.api") in ("alsa", "bluez5")}
    return [row for row in entries if row["type"] == NODE
            and props(row).get("media.class") == "Audio/Source"
            and (fixture or props(row).get("device.id") in hardware)
            and bool(props(row).get("node.name"))
            and not str(props(row).get("node.name", "")).endswith(".monitor")
            and props(row).get("device.class") != "monitor"
            and props(row).get("node.virtual") not in (True, "true", "1")
            and props(row).get("stream.monitor") not in (True, "true", "1")]


def exact_mic(entries, mic_serial, *, fixture=False):
    found = [row for row in microphones(entries, fixture=fixture)
             if str(props(row).get("object.serial")) == str(mic_serial)]
    if len(found) != 1:
        raise ValueError("SELECTED MICROPHONE IS NO LONGER AVAILABLE")
    return found[0]


def mic_ports(entries, ident):
    result = {}
    for row in entries:
        if row["type"] != PORT:
            continue
        p = props(row)
        if p.get("node.id") != ident or p.get("port.direction") != "out":
            continue
        channel = p.get("audio.channel")
        if channel in result or p.get("port.monitor") is True:
            raise ValueError("MICROPHONE CHANNELS COULD NOT BE VERIFIED")
        result[channel] = row["id"]
    if set(result) == {"MONO"}:
        return {"FL": result["MONO"], "FR": result["MONO"]}
    if set(result) == {"FL", "FR"}:
        return result
    raise ValueError("SELECT A MONO OR STEREO MICROPHONE")


def rec_target(session, entries):
    path = session.directory / "mix.json"
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, encoding="utf-8") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o600:
            raise ValueError("PX-6 MIX OWNER NOT VERIFIED")
        config = json.loads(stream.read(8192))
    if config.get("version") != 1 or config.get("prefix") != session.prefix:
        raise ValueError("PX-6 MIX OWNER NOT VERIFIED")
    try:
        receive, gain = config["inputs"]["rec"], config["strips"]["rec"]
        actual_output = signature(exact_sink(entries, serial(config["output"]), fixture=session.fixture))
        sink = node(entries, session.prefix + "rec", "Audio/Sink")
        send = node(entries, session.prefix + "rec-playback", "Stream/Output/Audio")
        if (signature(sink) != (receive["id"], serial(receive["serial"]))
                or signature(send) != (gain["id"], serial(gain["serial"]))):
            raise ValueError("PX-6 REC ROUTE HAS CHANGED")
    except (KeyError, TypeError) as error:
        raise ValueError("ENABLE A CURRENT PX-6 SPEAKER MIX FIRST") from error
    return signature(sink), signature(send), actual_output


def stop_child_with_parent(parent):
    """The PipeWire node must also vanish if its helper is killed."""
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(1, int(signal.SIGTERM), 0, 0, 0) != 0 or os.getppid() != parent:
        os._exit(127)


class LiveFeed:
    def __init__(self, session, selection, cancelled=lambda: False):
        self.session = session
        self.selection = selection
        self.cancelled = cancelled
        self.name = PREFIX + uuid4().hex
        self.capture_name = self.name + "-capture"
        self.send_name = self.name + "-to-rec"
        self.process = None

    def target(self, entries):
        return rec_target(self.session, entries)

    def muted(self, ident):
        return "[MUTED]" in self.session.command("wpctl", "get-volume", str(ident))

    def expected(self, entries):
        if self.target(entries) != self.route:
            raise ValueError("PX-6 REC ROUTE HAS CHANGED")
        mic = exact_mic(entries, self.selection, fixture=self.session.fixture)
        if signature(mic) != self.selected_mic:
            raise ValueError("MICROPHONE IDENTITY HAS CHANGED")
        capture = node(entries, self.capture_name, "Stream/Input/Audio")
        sender = node(entries, self.send_name, "Stream/Output/Audio")
        source = mic_ports(entries, mic["id"])
        recv = ports(entries, capture["id"], "in")
        send = ports(entries, sender["id"], "out")
        target = ports(entries, self.route[0][0], "in")
        allowed = ({(source[ch], recv[ch]) for ch in ("FL", "FR")}
                   | {(send[ch], target[ch]) for ch in ("FL", "FR")})
        owned = ({*recv.values(), *send.values()})
        actual = {pair for pair in links(entries).values() if owned.intersection(pair)}
        if not actual <= allowed:
            raise ValueError("UNEXPECTED MIC LINK // FEED STOPPED")
        return allowed, actual

    def __enter__(self):
        entries = self.session.graph()
        self.route = self.target(entries)
        self.selected_mic = signature(exact_mic(entries, self.selection, fixture=self.session.fixture))
        mic_ports(entries, self.selected_mic[0])
        if not self.muted(self.route[1][0]):
            raise ValueError("MUTE PX-6 REC BEFORE ENABLING")
        parent = os.getpid()
        options = (" node.autoconnect=false node.dont-fallback=true node.dont-reconnect=true "
                   "audio.position=[ FL FR ] }")
        try:
            self.process = subprocess.Popen([
                "pw-loopback", "-n", self.name, "-m", "[ FL FR ]", "-l", "20",
                "-i", "{ node.name=" + self.capture_name + options,
                "-o", "{ node.name=" + self.send_name + options,
            ], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                preexec_fn=lambda: stop_child_with_parent(parent))
            until = time.monotonic() + 4
            while time.monotonic() < until:
                if self.cancelled():
                    raise KeyboardInterrupt
                if self.process.poll() is not None:
                    raise ValueError("COULD NOT OPEN THE PX-7 FEED")
                try:
                    required, actual = self.expected(self.session.graph())
                    break
                except (RuntimeError, ValueError) as error:
                    if isinstance(error, ValueError) and str(error) != "both independent stereo ports are required":
                        raise
                    time.sleep(.05)
            else:
                raise ValueError("PX-7 FEED PORTS DID NOT APPEAR")
            if actual:
                raise ValueError("PX-7 FEED WAS AUTO-CONNECTED")
            # Prepare only the output half first, then start opening the
            # microphone after rechecking the REC fader is still muted.
            sender_id = node(self.session.graph(), self.send_name, "Stream/Output/Audio")["id"]
            sender = set(ports(self.session.graph(), sender_id, "out").values())
            installed = set()
            for pair in sorted(required, key=lambda pair: (pair[0] not in sender, pair)):
                if self.cancelled():
                    raise KeyboardInterrupt
                expected, actual = self.expected(self.session.graph())
                if expected != required or actual != installed or not self.muted(self.route[1][0]):
                    raise ValueError("ROUTE OR MUTE CHANGED // FEED NOT STARTED")
                self.session.command("pw-link", str(pair[0]), str(pair[1]))
                installed.add(pair)
            if not self.ready() or not self.muted(self.route[1][0]):
                raise ValueError("COULD NOT VERIFY MUTED PX-7 LIVE ROUTE")
            return self
        except BaseException:
            self.__exit__()
            raise

    def ready(self):
        if not self.process or self.process.poll() is not None:
            return False
        desired, actual = self.expected(self.session.graph())
        return actual == desired

    def __exit__(self, *_):
        if self.process is not None:
            SpeakerMix._stop(self.process)


def observed_mic(session, selection):
    entries = session.graph()
    if selection == "default":
        inspected = session.command("wpctl", "inspect", "@DEFAULT_AUDIO_SOURCE@")
        match = re.match(r"\s*id ([0-9]+),", inspected)
        if not match:
            return None
        rows = [row for row in microphones(entries) if row["id"] == int(match[1])]
        if len(rows) != 1:
            return None
        selection = props(rows[0]).get("object.serial")
    wanted = serial(selection)
    found = exact_mic(entries, wanted)
    text = session.command("wpctl", "get-volume", str(found["id"]))
    if not re.fullmatch(r"Volume: [0-9]+(?:\.[0-9]+)?\s*", text):
        return None
    if signature(exact_mic(session.graph(), wanted)) != signature(found):
        return None
    return str(wanted)


def emit(state, **values):
    print(json.dumps({"state": state, **values}), flush=True)


def main():
    arg = argparse.ArgumentParser(description=__doc__)
    action = arg.add_mutually_exclusive_group(required=True)
    action.add_argument("--list", action="store_true")
    action.add_argument("--mic", type=serial)
    action.add_argument("--mic-status", metavar="SERIAL_OR_DEFAULT")
    cli = arg.parse_args()
    session = UserGraph()
    if cli.mic_status:
        try:
            ready = observed_mic(session, cli.mic_status)
        except (ValueError, RuntimeError, OSError, subprocess.SubprocessError):
            ready = None
        emit("mic-status", request=cli.mic_status, serial=ready)
        return
    if cli.list:
        entries = session.graph()
        payload = [{"serial": str(props(row)["object.serial"]),
                    "name": str(props(row).get("node.description") or props(row)["node.name"])[:140]}
                   for row in microphones(entries) if props(row).get("object.serial")]
        try:
            _, rec, _ = rec_target(session, entries)
            muted = "[MUTED]" in session.command("wpctl", "get-volume", str(rec[0]))
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError):
            target = False
            muted = False
        else:
            target = True
        emit("choices", devices=payload, target=target, muted=muted)
        return

    def stop(*_):
        raise KeyboardInterrupt

    signal.signal(signal.SIGTERM, stop)
    # No detached or CLI-created feed may survive the owning interface.
    if os.isatty(0):
        raise ValueError("ENABLE THE FEED FROM PX-7 LIVE MODE")
    try:
        def closed():
            return bool(select.select([0], [], [], 0)[0])

        if closed():
            return
        with LiveFeed(session, cli.mic, cancelled=closed) as feed:
            emit("live")
            while not select.select([0], [], [], .20)[0]:
                if not feed.ready():
                    raise ValueError("MIC OR PX-6 DISCONNECTED // FEED STOPPED")
    except KeyboardInterrupt:
        return


if __name__ == "__main__":
    try:
        main()
    except (ValueError, RuntimeError, OSError, subprocess.SubprocessError) as error:
        emit("failed", reason=str(error).upper()[:145])
        raise SystemExit(1)
