#!/usr/bin/env python3
"""One seated PX-6 main mix to an explicitly chosen separate Tray monitor."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import re
import select
import signal
import subprocess
import sys
import time
from uuid import uuid4

from audio_io_owner import owner_manifest, resolve_output, secure_read
from media_deck_patch import assert_private_graph, CHANNELS, ports, props
from px6_speaker_session import UserGraph, eligible_output, exact_sink
from px6_speaker_mix import node, signature

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "media"))
from hifi_deck_out import Graph, LINK, PORT, process_client, serial, stop

SOURCE = "px6:main-mix-out"
TAG = "post-apollo.tray-audio"


def live_graph():
    fixture = os.environ.get("PA_PATCHBAY_PRIVATE") == "1"
    if fixture:
        assert_private_graph()
    else:
        UserGraph()
    return Graph(dict(os.environ)), fixture


def number(value):
    if not isinstance(value, str) or not re.fullmatch(r"[1-9][0-9]{0,19}", value):
        raise ValueError("SELECT A VERIFIED OUTPUT")
    return int(value)


def main_output():
    return number(json.loads(secure_read(owner_manifest(SOURCE)))["output"])


def level(value):
    if type(value) is not int or not 0 <= value <= 100:
        raise ValueError("INVALID TRAY LEVEL")
    return value


def path_exists(items, start, end, ignore=""):
    edges = {}
    for item in items:
        if item["type"] == LINK and (not ignore or props(item).get(TAG) != ignore):
            edge = item.get("info") or {}
            edges.setdefault(edge.get("output-node-id"), set()).add(edge.get("input-node-id"))
    # PipeWire links alone do not show the transfer inside a loopback
    # process (CUE, monitor, etc.). Conservatively treat an audio capture
    # and playback belonging to the same client as a possible bridge.
    captures, sends = {}, {}
    own = "post-apollo-tray-audio-" + ignore + "-" if ignore else ""
    for node_row in items:
        if node_row["type"] != "PipeWire:Interface:Node":
            continue
        node_props = props(node_row)
        client = node_props.get("client.id")
        if client is None or (own and str(node_props.get("node.name", "")).startswith(own)):
            continue
        kind = node_props.get("media.class")
        if kind == "Stream/Input/Audio":
            captures.setdefault(client, []).append(node_row["id"])
        if kind == "Stream/Output/Audio":
            sends.setdefault(client, set()).add(node_row["id"])
    for client, ids in captures.items():
        for node_id in ids:
            edges.setdefault(node_id, set()).update(sends.get(client, ()))
    scan, seen = [start], set()
    while scan:
        here = scan.pop()
        if here == end:
            return True
        if here not in seen:
            seen.add(here)
            scan.extend(edges.get(here, ()))
    return False


class TrayRoute:
    def __init__(self, graph, fixture, port, epoch, output, initial):
        if port != SOURCE:
            raise ValueError("TRAY REQUIRES PX-6 MAIN MIX")
        self.graph, self.fixture = graph, fixture
        self.epoch, self.output, self.initial = epoch, number(output), level(initial)
        self.token = uuid4().hex
        self.prefix = "post-apollo-tray-audio-" + self.token
        self.cleanup = ExitStack()
        self.loop = self.lease = self.pins = None

    def endpoints(self, items):
        source = resolve_output(items, SOURCE, self.epoch)
        own_output = main_output()
        if own_output == self.output:
            raise ValueError("TRAY OUTPUT MUST DIFFER FROM PX-6 MAIN SPEAKER")
        target = exact_sink(items, self.output, fixture=self.fixture)
        exact_sink(items, own_output, fixture=self.fixture)
        if path_exists(items, target["id"], source.node_id, self.token):
            raise ValueError("TRAY AUDIO FEEDBACK")
        if path_exists(items, source.node_id, target["id"], self.token):
            raise ValueError("PX-6 ALREADY FEEDS THIS OUTPUT")
        return source, target, own_output

    def inspect(self, items):
        source, target, own_output = self.endpoints(items)
        cap = node(items, self.prefix + "-capture", "Stream/Input/Audio")
        send = node(items, self.prefix + "-playback", "Stream/Output/Audio")
        if self.loop.poll() is not None or not all(process_client(items, n, self.loop.pid) for n in (cap, send)):
            raise ValueError("TRAY STREAM IDENTITY FAILED")
        a = ports(items, source.node_id, "out", monitor=True)
        b = ports(items, cap["id"], "in")
        c = ports(items, send["id"], "out")
        d = ports(items, target["id"], "in")
        watch = set((*a.values(), *b.values(), *c.values(), *d.values()))
        port_ids = tuple(sorted((p["id"], serial(p)) for p in items if p["type"] == PORT and p["id"] in watch))
        if len(port_ids) != 8:
            raise ValueError("TRAY AUDIO PORT IDENTITY FAILED")
        pins = (source, signature(cap), signature(send), signature(target), own_output, port_ids)
        pairs = ([(source.node_id, a[ch], cap["id"], b[ch]) for ch in CHANNELS]
                 + [(send["id"], c[ch], target["id"], d[ch]) for ch in CHANNELS])
        touched = [edge for edge in items if edge["type"] == LINK and edge.get("info")
                   and (edge["info"]["output-port-id"] in c.values() or edge["info"]["input-port-id"] in b.values())]
        return pins, pairs, touched, send["id"]

    def enter(self):
        self.endpoints(self.graph.snapshot())
        policy = "node.autoconnect=false node.dont-reconnect=true node.dont-fallback=true"
        self.loop = subprocess.Popen([
            "/usr/bin/pw-loopback", "-n", self.prefix, "-m", "[ FL FR ]", "-l", "20",
            "-i", "{ node.name=" + self.prefix + "-capture " + policy + " }",
            "-o", "{ node.name=" + self.prefix + "-playback " + policy + " }",
        ], env=self.graph.env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.cleanup.callback(stop, self.loop)
        until = time.monotonic() + 2
        while time.monotonic() < until:
            try:
                self.pins, pairs, existing, playback = self.inspect(self.graph.snapshot())
                break
            except (RuntimeError, ValueError) as exc:
                if isinstance(exc, ValueError) and str(exc) != "both independent stereo ports are required":
                    raise
                time.sleep(.04)
        else:
            raise ValueError("TRAY STREAM NOT AVAILABLE")
        if existing:
            raise ValueError("TRAY STREAM ALREADY CONNECTED")
        # Write only our PID-proven stream gain before installing any links.
        self.write_level(playback, self.initial)
        self.lease = self.graph.cli([
            "create-link " + " ".join(map(str, pair)) + f" {{ object.linger=false {TAG}={self.token} }}"
            for pair in pairs
        ])
        self.cleanup.callback(stop, self.lease)
        until = time.monotonic() + 1
        while time.monotonic() < until:
            if self.verified() is not None:
                return
            time.sleep(.03)
        raise ValueError("EXACT TRAY STEREO ROUTE DID NOT VERIFY")

    def verified(self):
        if self.lease.poll() is not None:
            raise ValueError("TRAY AUDIO ROUTE LOST")
        pins, pairs, actual, playback = self.inspect(self.graph.snapshot())
        expected = {(a, b) for _, a, _, b in pairs}
        received = {(edge["info"]["output-port-id"], edge["info"]["input-port-id"]) for edge in actual}
        if pins == self.pins and received == expected and len(actual) == len(expected) and all(
                props(edge).get(TAG) == self.token for edge in actual):
            return playback
        return None

    def write_level(self, playback, volume):
        subprocess.run(["/usr/bin/wpctl", "set-volume", str(playback), str(level(volume) / 100)],
                       env=self.graph.env, check=True, timeout=1,
                       stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def change_control(self, line):
        request = json.loads(line)
        muted = (isinstance(request, dict) and request.keys() == {"mute"}
                 and type(request["mute"]) is bool)
        value = request["mute"] if muted else level(request)
        playback = self.verified()
        if playback is None:
            raise ValueError("TRAY SOURCE OR OUTPUT LOST")
        if muted:
            # As with level, write only to the verified ephemeral Tray stream;
            # never to the sink, source, another app, or the desktop default.
            subprocess.run(["/usr/bin/wpctl", "set-mute", str(playback), "1" if value else "0"],
                           env=self.graph.env, check=True, timeout=1,
                           stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return {"state": "mute", "muted": value}
        self.write_level(playback, value)
        return {"state": "level", "level": value}

    def run(self):
        with self.cleanup:
            self.enter()
            print('{"state":"ready"}', flush=True)
            pending = b""
            while True:
                playback = self.verified()
                if playback is None:
                    raise ValueError("TRAY SOURCE OR OUTPUT LOST")
                if not select.select([sys.stdin], [], [], .25)[0]:
                    continue
                chunk = os.read(sys.stdin.fileno(), 4096)
                if not chunk:
                    return
                pending += chunk
                while b"\n" in pending:
                    line, pending = pending.split(b"\n", 1)
                    if len(line) > 16:
                        raise ValueError("INVALID TRAY LEVEL")
                    print(json.dumps(self.change_control(line)), flush=True)
                if len(pending) > 16:
                    raise ValueError("INVALID TRAY LEVEL")


def main(argv):
    graph, fixture = live_graph()
    if argv == ["--outputs"]:
        try:
            main = main_output()
            items = graph.snapshot()
            exact_sink(items, main, fixture=fixture)
        except (OSError, ValueError, KeyError, RuntimeError):
            print('{"devices":[]}')
            return
        print(json.dumps({"devices": [
            {"serial": str(serial(item)), "name": str(props(item).get("node.description") or props(item)["node.name"])}
            for item in items if eligible_output(items, item, fixture=fixture) and serial(item) != main
        ]}))
        return
    if len(argv) != 4:
        raise ValueError("TRAY REQUIRES EXACT SOURCE, OWNER, OUTPUT AND LEVEL")
    TrayRoute(graph, fixture, *argv[:3], int(argv[3])).run()


if __name__ == "__main__":
    def stop_requested(*_):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop_requested)
    try:
        main(sys.argv[1:])
    except KeyboardInterrupt:
        pass
    except (OSError, KeyError, TypeError, RuntimeError, ValueError, subprocess.SubprocessError) as exc:
        print(json.dumps({"state": "failed", "error": str(exc)}), flush=True)
        sys.exit(1)
