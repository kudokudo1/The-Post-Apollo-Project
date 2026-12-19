#!/usr/bin/env python3
"""An explicit output-device change for one verified local Pulse playback stream."""
from __future__ import annotations

import argparse
from contextlib import AbstractContextManager
import ctypes as c
import json
import os
import re
import stat
import subprocess
import time
from uuid import uuid4

from media_deck_patch import props
from px6_speaker_session import UserGraph, eligible_output
from px7_live_feed import serial

NODE = "PipeWire:Interface:Node"
LINK = "PipeWire:Interface:Link"


def app_restore_key(properties):
    # WirePlumber gives notification roles a cross-app key, then checks
    # application.id before application.name. Never fall through to
    # media names, tabs, or machine-dependent node labels.
    if properties.get("media.role") == "Notification":
        return None
    app_id = properties.get("application.id")
    app_name = properties.get("application.name")
    binary = properties.get("application.process.binary")

    def comparable(value):
        if not isinstance(value, str) or not re.fullmatch(r"[A-Za-z0-9 ._-]{2,80}", value):
            return ""
        words = re.sub(r"[^a-z0-9]+", " ", value.lower()).strip()
        return re.sub(r"(?: browser| bin| media player| desktop)$", "", words)

    app_scope = comparable(app_name)
    binary_scope = comparable(binary)
    stable_pair = bool(app_scope and app_scope == binary_scope and app_scope not in {
        "chromium", "audio", "audio stream", "playback", "player", "application", "alsa plug in",
        "pipewire", "pulseaudio", "pulse", "pacat", "pw cat"})
    if app_id:
        if not isinstance(app_id, str) or app_id.lower() in {
            "org.chromium.chromium", "com.google.chromium", "chromium"}:
            return None
        if re.fullmatch(r"[A-Za-z0-9_]+(?:[.-][A-Za-z0-9_]+){2,8}", app_id):
            return "application.id", app_id
        if stable_pair and comparable(app_id) == app_scope:
            return "application.id", app_id
        return None
    return ("application.name", app_name) if stable_pair else None


class PulseControl(AbstractContextManager):
    """Keep one control connection so a server restart cannot reuse an index."""

    Callback = c.CFUNCTYPE(None, c.c_void_p, c.c_int, c.c_void_p)

    def __init__(self, address):
        self.address = address
        self.name = "post-apollo-empress-output-" + uuid4().hex
        self.lib = c.CDLL("libpulse.so.0")
        ptr, sint, uint = c.c_void_p, c.c_int, c.c_uint32
        for name, args, result in (
            ("pa_mainloop_new", [], ptr), ("pa_mainloop_get_api", [ptr], ptr),
            ("pa_mainloop_iterate", [ptr, sint, ptr], sint), ("pa_mainloop_free", [ptr], None),
            ("pa_context_new", [ptr, c.c_char_p], ptr),
            ("pa_context_connect", [ptr, c.c_char_p, sint, ptr], sint),
            ("pa_context_get_state", [ptr], sint), ("pa_context_get_index", [ptr], uint),
            ("pa_context_disconnect", [ptr], None), ("pa_context_unref", [ptr], None),
            ("pa_context_move_sink_input_by_index", [ptr, uint, uint, self.Callback, ptr], ptr),
            ("pa_operation_unref", [ptr], None),
        ):
            function = getattr(self.lib, name)
            function.argtypes, function.restype = args, result
        self.loop = self.context = None

    def __enter__(self):
        try:
            self.loop = self.lib.pa_mainloop_new()
            if not self.loop:
                raise ValueError("audio control unavailable")
            self.context = self.lib.pa_context_new(self.lib.pa_mainloop_get_api(self.loop), self.name.encode())
            if not self.context or self.lib.pa_context_connect(self.context, self.address.encode(), 1, None) < 0:
                raise ValueError("local audio control unavailable")
            self.wait(lambda: self.lib.pa_context_get_state(self.context) == 4)
            return self
        except BaseException:
            self.__exit__()
            raise

    def wait(self, done):
        expires = time.monotonic() + 2.5
        while not done():
            if (time.monotonic() >= expires or self.lib.pa_context_get_state(self.context) >= 5
                    or self.lib.pa_mainloop_iterate(self.loop, 0, None) < 0):
                raise ValueError("local audio control was disconnected")
            time.sleep(.008)

    def verify_session(self, clients):
        index = self.lib.pa_context_get_index(self.context)
        matches = [row for row in clients if row.get("index") == index
                   and row.get("properties", {}).get("application.name") == self.name]
        if len(matches) != 1 or self.lib.pa_context_get_state(self.context) != 4:
            raise ValueError("audio server identity changed")

    def move(self, source_index, sink_index):
        outcome = []

        @self.Callback
        def received(_context, success, _userdata):
            outcome.append(success == 1)

        operation = self.lib.pa_context_move_sink_input_by_index(self.context, source_index, sink_index, received, None)
        if not operation:
            raise ValueError("selected stream could not be moved")
        try:
            self.wait(lambda: bool(outcome))
        finally:
            self.lib.pa_operation_unref(operation)
        if not outcome[0]:
            raise ValueError("selected stream or device no longer accepts the move")

    def __exit__(self, *_):
        if self.context:
            self.lib.pa_context_disconnect(self.context)
            self.lib.pa_context_unref(self.context)
        if self.loop:
            self.lib.pa_mainloop_free(self.loop)
        self.context = self.loop = None


class StreamOutputs:
    def __init__(self, session):
        self.session = session
        self.socket = session.runtime / "pulse" / "native"
        self.address = "unix:" + str(self.socket)
        self.fingerprint = self.server_id()

    def server_id(self):
        result = []
        for path in (self.socket, self.session.runtime / "pipewire-0"):
            info = path.lstat()
            if not stat.S_ISSOCK(info.st_mode) or info.st_uid != os.getuid():
                raise ValueError("local audio server not verified")
            result.append((info.st_dev, info.st_ino))
        return tuple(result)

    def pulse(self, kind):
        if self.server_id() != self.fingerprint:
            raise ValueError("audio server identity changed")
        return json.loads(self.session.command("pactl", "--server", self.address, "--format=json", "list", kind))

    @staticmethod
    def index(row, native, media_class):
        p = row.get("properties", {})
        ident = props(native).get("object.serial")
        index = row.get("index")
        return (row.get("driver") == "PipeWire" and type(index) is int and 0 < index < (1 << 32) - 1
                and index == ident and p.get("object.serial") == str(ident)
                and p.get("object.id") == str(native["id"]) and p.get("media.class") == media_class)

    def state(self, selected):
        sources, sinks = self.pulse("sink-inputs"), self.pulse("sinks")
        graph = self.session.graph()
        def matching_node(value, media_class):
            possibilities = [item for item in graph if item.get("type") == NODE
                             and props(item).get("object.serial") == value
                             and props(item).get("media.class") == media_class]
            if len(possibilities) != 1:
                raise ValueError("selected object unavailable or ambiguous")
            return possibilities[0]

        native = matching_node(selected, "Stream/Output/Audio")
        identity = app_restore_key(props(native))
        if not identity:
            raise ValueError("no safely scoped app identity for a remembered output")
        binary = props(native).get("application.process.binary")
        if any(item is not native and item.get("type") == NODE
               and props(item).get("media.class") == "Stream/Output/Audio"
               and app_restore_key(props(item)) == identity
               and (not binary or props(item).get("application.process.binary") != binary)
               for item in graph):
            raise ValueError("more than one application uses this restore identity")
        exact = [who for who in sources if self.index(who, native, "Stream/Output/Audio")]
        if len(exact) != 1:
            raise ValueError("selected stream is not a verified Pulse playback stream")
        current = exact[0].get("sink")
        if type(current) is not int:
            raise ValueError("selected stream has no verified output")
        old = matching_node(current, "Audio/Sink")
        if sum(self.index(which, old, "Audio/Sink") for which in sinks) != 1:
            raise ValueError("current output could not be verified")
        destinations = {info.get("input-node-id") for edge in graph if edge.get("type") == LINK
                        and (info := edge.get("info") or {}).get("output-node-id") == native["id"]}
        if destinations != {old["id"]}:
            raise ValueError("selected playback route is not unique")
        choices = []
        for item in graph:
            if not eligible_output(graph, item, fixture=self.session.fixture):
                continue
            if sum(self.index(which, item, "Audio/Sink") for which in sinks) != 1:
                continue
            p = props(item)
            choices.append({"serial": str(p["object.serial"]),
                            "name": str(p.get("node.description") or p.get("node.name") or "Audio output")[:110]})
        return current, choices, identity, props(native).get("state.restore-target")

    def remember_status(self, restore):
        if restore is False or restore == "false":
            return "disabled"
        try:
            setting = self.session.command("wpctl", "settings", "node.stream.restore-target")
        except (OSError, subprocess.SubprocessError):
            return "unknown"
        matches = re.findall(r"(?im)^\s*Value:\s*(true|false)\b", setting)
        return ("enabled" if matches[0].lower() == "true" else "disabled") if len(matches) == 1 else "unknown"

    def move(self, source, target, expected, restore_key):
        target = str(target)
        with PulseControl(self.address) as control:
            # Authentication and graph membership checks are limited to this
            # local server; if it restarted, this context cannot reconnect.
            control.verify_session(self.pulse("clients"))
            current, choices, app, restore = self.state(source)
            if (current != expected or restore_key != ":".join(app)
                    or target not in {item["serial"] for item in choices}):
                raise ValueError("source or output changed; open the picker again")
            if self.server_id() != self.fingerprint:
                raise ValueError("audio server identity changed")
            if target != str(current):
                control.move(source, int(target))
            until = time.monotonic() + 2.8
            while time.monotonic() < until:
                try:
                    verified, _, current_app, _ = self.state(source)
                    if str(verified) == target and current_app == app:
                        return verified, self.remember_status(restore)
                except ValueError:
                    pass
                time.sleep(.08)
            raise ValueError("move was not confirmed; reopen the output picker to see the current route")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=serial)
    parser.add_argument("--target", type=serial)
    parser.add_argument("--expect", type=serial)
    parser.add_argument("--restore-key")
    args = parser.parse_args()
    if len({value is None for value in (args.target, args.expect, args.restore_key)}) != 1:
        parser.error("provide a chosen output, its expected prior route, and the exact app restore key")
    route = StreamOutputs(UserGraph())
    if args.target is None:
        current, devices, app, restore = route.state(args.source)
        emit("choices", current=str(current), devices=devices, restoreKey=":".join(app),
             remember=route.remember_status(restore))
    else:
        current, remember = route.move(args.source, args.target, args.expect, args.restore_key)
        emit("moved", current=str(current), remember=remember)


def emit(state, **data):
    print(json.dumps({"state":state, **data}), flush=True)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        reason = "local app output control unavailable" if isinstance(error, OSError) else str(error)
        emit("failed", reason=reason.upper()[:135])
        raise SystemExit(1)
