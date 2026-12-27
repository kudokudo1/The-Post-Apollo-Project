#!/usr/bin/env python3
"""Feed the extra PX-6 strip from an exact owned stereo or tip-mono socket claim."""
from contextlib import contextmanager
from dataclasses import dataclass
import json
import os
import re
import signal
import select
import subprocess
import sys
import time
from uuid import uuid4

from audio_io_owner import owner_manifest, resolve_output, secure_read
from media_deck_patch import CHANNELS, assert_private_graph, graph, links, ports, props
from px6_speaker_session import UserGraph, exact_sink

DESTINATION = "px6:main-mix-out"
TAG = "post-apollo.px6.patch-in"


@dataclass(frozen=True)
class Route:
    source: int
    target: int
    pairs: tuple
    output: str


def plan(entries, port, epoch, expected_speaker=None, mode="stereo"):
    if mode not in ("stereo", "mono"):
        raise ValueError("PATCH IN MODE UNAVAILABLE")
    if port == DESTINATION:
        raise ValueError("PATCH IN CANNOT FEED ITS OWN MIX")
    producer = resolve_output(entries, port, epoch, for_px6_patch=True)
    mix = json.loads(secure_read(owner_manifest(DESTINATION)))
    output = mix["output"]
    if not isinstance(output, str) or not re.fullmatch(r"[1-9][0-9]{0,19}", output):
        raise ValueError("PATCH IN REQUIRES AN EXPLICIT PX-6 SPEAKER")
    if expected_speaker is not None:
        strip = mix["strips"]["patch"]
        if expected_speaker != [strip["id"], strip["serial"], output]:
            raise ValueError("PATCH IN SPEAKER CHANGED")
    if producer.local_speaker_serial == output:
        raise ValueError("HI-FI AUX AND PX-6 REQUIRE DIFFERENT SPEAKERS")
    exact_sink(entries, int(output), fixture=os.environ.get("PA_PATCHBAY_PRIVATE") == "1")
    consumer = resolve_output(entries, DESTINATION, mix["audioOutputs"][DESTINATION]["epoch"])
    target = mix["inputs"]["patch"]
    name = mix["prefix"] + "patch"
    rows = [item for item in entries if item["type"] == "PipeWire:Interface:Node" and item["id"] == target["id"]
            and props(item).get("node.name") == name and str(props(item).get("object.serial")) == target["serial"]
            and props(item).get("media.class") == "Audio/Sink"]
    if len(rows) != 1 or producer.node_id in (consumer.node_id, target["id"]):
        raise ValueError("PATCH IN NODE MISSING OR SELF-CONNECTED")
    if producer.node_id in [item["id"] for item in mix["inputs"].values()]:
        raise ValueError("PATCH IN CANNOT FEED AN OWNED MIX STRIP BACK")
    incoming = ports(entries, target["id"], "in")
    outgoing = ports(entries, producer.node_id, "out", monitor=True)
    downstream = {}
    for item in entries:
        info = item.get("info") or {}
        if item["type"] == "PipeWire:Interface:Link":
            downstream.setdefault(info.get("output-node-id"), set()).add(info.get("input-node-id"))
    pending, seen = [target["id"]], set()
    while pending:
        current = pending.pop()
        if current == producer.node_id:
            raise ValueError("PATCH IN FEEDBACK")
        if current not in seen:
            seen.add(current)
            pending.extend(downstream.get(current, ()))
    # TRS mono uses the single physical tip/left signal on both mixer
    # channels. This is not an automatic sum of a stereo source's two pins.
    pairs = tuple((outgoing[ch if mode == "stereo" else "FL"], incoming[ch]) for ch in CHANNELS)
    return Route(producer.node_id, target["id"], pairs, output)


def exact_links(entries, route, token):
    actual = links(entries)
    existing = {i: pair for i, pair in actual.items() if pair[1] in {b for _, b in route.pairs}}
    authorized = {i for i in existing if any(item["id"] == i and item["type"] == "PipeWire:Interface:Link"
                                             and props(item).get(TAG) == token for item in entries)}
    return set(existing.values()) == set(route.pairs) and len(existing) == 2 and set(existing) == authorized


@contextmanager
def connect(read_graph, port, epoch, expected_speaker=None, mode="stereo"):
    snapshot = read_graph()
    route = plan(snapshot, port, epoch, expected_speaker, mode)
    if any(b in {y for _, y in route.pairs} for _, b in links(snapshot).values()):
        raise ValueError("PATCH IN ALREADY HAS A SOURCE")
    token = uuid4().hex
    child = subprocess.Popen(["/usr/bin/pw-cli"], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True)
    def valid():
        snapshot = read_graph()
        return child.poll() is None and plan(snapshot, port, epoch, expected_speaker, mode) == route and exact_links(snapshot, route, token)
    try:
        child.stdin.write("".join(f"create-link {route.source} {a} {route.target} {b} "
                                  f"{{ object.linger=false {TAG}={token} }}\n" for a,b in route.pairs))
        child.stdin.flush()
        deadline = time.monotonic() + 1.5
        while not valid():
            if time.monotonic() >= deadline or child.poll() is not None:
                raise ValueError("EXACT PATCH IN LINK DID NOT VERIFY")
            time.sleep(.05)
        yield valid
    finally:
        child.stdin.close()
        if child.poll() is None:
            child.terminate()
            try:
                child.wait(.4)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait(.4)


def main():
    if len(sys.argv) not in (3,4,5):
        raise ValueError("PATCH IN REQUIRES ONE OWNED SOURCE")
    expected = json.loads(sys.argv[3]) if len(sys.argv) >= 4 else None
    mode = sys.argv[4] if len(sys.argv) == 5 else "stereo"
    if expected is not None and (not isinstance(expected, list) or len(expected) != 3
            or type(expected[0]) is not int or expected[0] <= 0
            or any(not isinstance(s, str) or not re.fullmatch(r"[1-9][0-9]{0,19}",s)
                   for s in expected[1:])):
        raise ValueError("INVALID PATCH IN SPEAKER TICKET")
    if os.environ.get("PA_PATCHBAY_PRIVATE") == "1":
        assert_private_graph()
        read = graph
    else:
        read = UserGraph().graph
    def stop(*_):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, stop)
    try:
        if mode == "split":
            from px6_patch_split import SplitMatrix, normalized_balance
            with SplitMatrix(read,*sys.argv[1:3],expected) as matrix:
                print("PATCH IN READY",flush=True)
                print("PATCH IN BALANCE 0",flush=True)
                while matrix.validate():
                    if not select.select([sys.stdin],[],[],.4)[0]:continue
                    line=sys.stdin.readline(128)
                    if not line or len(line)>=128 or not line.endswith("\n"):
                        raise ValueError("SPLIT COMMAND STREAM CLOSED OR INVALID")
                    request=json.loads(line)
                    if not isinstance(request,dict) or set(request)!={"balance"}:
                        raise ValueError("INVALID SPLIT BALANCE COMMAND")
                    value=matrix.set_balance(normalized_balance(request["balance"]))
                    print("PATCH IN BALANCE "+str(value),flush=True)
            raise ValueError("PATCH IN SPLIT SOURCE OR ROUTE LOST")
        with connect(read, *sys.argv[1:3], expected, mode) as valid:
            print("PATCH IN READY", flush=True)
            while valid():
                time.sleep(.4)
            raise ValueError("PATCH IN SOURCE OR ROUTE LOST")
    except KeyboardInterrupt:
        return


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError, KeyError, TypeError, subprocess.SubprocessError) as error:
        print("PATCH IN // " + str(error), flush=True)
        sys.exit(1)
