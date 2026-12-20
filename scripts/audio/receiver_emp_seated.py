#!/usr/bin/env python3
"""One explicit unassigned playback stream to the provisioned Receiver EMP IN."""
from __future__ import annotations
import argparse
from contextlib import contextmanager
import fcntl
import json
import os
from pathlib import Path
import secrets
import select
import signal
import stat
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "media"))
from dedicated_hifi_owner import pin_graph, exited
from hifi_deck_out import Graph, audio_ports, serial, sink, stop, props, NODE, LINK, connections
from px6_source_assignment import plan_source_assignments
from media_deck_patch import ports
from px6_speaker_mix import node, signature, PREFIX
from px6_speaker_session import exact_sink, LIVE_PREFIX

RECEIVER = "post_apollo_receiver_emp_in"

def exact_speaker_strip(entries, manifest, *, fixture=False, strip="emp"):
    """Resolve only an exact strip and already-selected output in the owned speaker session."""
    if strip not in ("emp", "rad", "wx", "lib"):
        raise ValueError('Unknown speaker strip')
    info = manifest.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o600:
        raise ValueError("An owned PX-6 speaker session is required")
    contract = json.loads(manifest.read_text())
    prefix = PREFIX if fixture else LIVE_PREFIX
    if contract.get("version") != 1 or contract.get("prefix") != prefix or not contract.get("output"):
        raise ValueError("Choose an explicit PX-6 speaker before patching")
    chosen = exact_sink(entries, int(contract["output"]), fixture=fixture)
    emp = sink(entries, prefix + strip)
    mix = sink(entries, prefix + "speaker")
    levels = node(entries, prefix + strip + "-playback", "Stream/Output/Audio")
    def pin(entry, ticket):
        return signature(entry) == (ticket["id"], int(ticket["serial"]))
    if not pin(emp, contract["inputs"][strip]) or not pin(levels, contract["strips"][strip]):
        raise ValueError("The exact PX-6 speaker strip changed")
    channel = node(entries, prefix + strip + "-capture", "Stream/Input/Audio")
    last_capture = node(entries, prefix + "speaker-device-capture", "Stream/Input/Audio")
    last_send = node(entries, prefix + "speaker-device-send", "Stream/Output/Audio")
    def wired(source, target, monitor=False):
        start = ports(entries, source["id"], "out", monitor=monitor)
        end = ports(entries, target["id"], "in")
        expected = {(start[ch], end[ch]) for ch in ("FL", "FR")}
        visible = {pair for pair in connections(entries) if pair[0] in start.values()
                   or (monitor and pair[1] in end.values())}
        if visible != expected:
            raise ValueError("The explicit speaker path is not isolated stereo")
    wired(emp, channel, monitor=True)
    wired(levels, mix)
    wired(mix, last_capture, monitor=True)
    wired(last_send, chosen)
    return emp, (signature(emp), signature(channel), signature(levels),
                 signature(mix), signature(last_capture), signature(last_send), signature(chosen))


def exact_speaker_bridge(entries, receiver, manifest, *, fixture=False, strip="emp"):
    target, proof = exact_speaker_strip(entries, manifest, fixture=fixture, strip=strip)
    return target, (signature(receiver), *proof)


class EmpSeat:
    def __init__(self, graph, stream_serial, stream_id, manifest=None, *, fixture=False):
        self.graph, self.selected = graph, (stream_serial, stream_id)
        self.manifest, self.fixture = manifest, fixture
        self.token = secrets.token_hex(16)
        self.handle = self.pins = None

    def inspect(self):
        entries = self.graph.snapshot()
        source, = plan_source_assignments(entries, [("emp", self.selected[0])])
        if source.node_id != self.selected[1]:
            raise ValueError("Selected stream changed")
        source_node, = [node for node in entries if node["type"] == NODE and node["id"] == source.node_id]
        target = sink(entries, RECEIVER)
        inputs = audio_ports(entries, target, "in")
        pairs = {(source.ports[i], inputs[channel]["id"]) for i, channel in enumerate(("FL", "FR"))}
        commands = [(source.node_id, source.ports[i], target["id"], inputs[ch]["id"])
                    for i, ch in enumerate(("FL", "FR"))]
        route_pin = ()
        source_bound = set(source.ports)
        input_bound = {p["id"] for p in inputs.values()}
        if self.manifest is not None:
            emp, route_pin = exact_speaker_bridge(entries, target, self.manifest, fixture=self.fixture)
            monitor = ports(entries, target["id"], "out", monitor=True)
            employee = ports(entries, emp["id"], "in")
            for ch in ("FL", "FR"):
                pairs.add((monitor[ch], employee[ch]))
                commands.append((target["id"], monitor[ch], emp["id"], employee[ch]))
            source_bound.update(monitor.values())
            input_bound.update(employee.values())
        touched = {}
        for row in entries:
            if row["type"] != LINK or not row.get("info"):
                continue
            pair = (row["info"]["output-port-id"], row["info"]["input-port-id"])
            if pair[0] in source_bound or pair[1] in input_bound:
                if pair in touched:
                    raise ValueError("Duplicate audio links cannot be owned safely")
                touched[pair] = row
        pins = source, props(source_node).get("client.id"), serial(target), target["id"], tuple(
            sorted((row["id"], serial(row)) for row in entries
                   if row["id"] in source_bound | input_bound)), route_pin
        return entries, pins, commands, pairs, touched

    def __enter__(self):
        entries, self.pins, commands, pairs, touched = self.inspect()
        if touched:
            raise ValueError("App already has an output or Receiver EMP IN is occupied; no audio moved")
        self.handle = self.graph.cli([
            " ".join(("create-link", *(str(part) for part in endpoints))) + " "
            "{ object.linger=false post-apollo.deck-out.link=" + self.token + " }"
            for endpoints in commands
        ])
        try:
            until = time.monotonic() + .75
            while time.monotonic() < until and self.handle.poll() is None:
                if self.ready():
                    return self
                time.sleep(.03)
            raise RuntimeError("Could not verify the Receiver EMP stereo links")
        except BaseException:
            self.__exit__()
            raise

    def ready(self):
        if not self.handle or self.handle.poll() is not None:
            return False
        _, pins, _, pairs, touched = self.inspect()
        return (pins == self.pins and touched.keys() == pairs
                and all(props(link).get("post-apollo.deck-out.link") == self.token for link in touched.values()))

    def __exit__(self, *_):
        stop(self.handle)


@contextmanager
def lease_graph():
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    if runtime != Path("/run/user") / str(os.getuid()) or os.getuid() == 0:
        raise ValueError("Select the current user PipeWire graph")
    info = runtime.lstat()
    if info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) != 0o700:
        raise ValueError("User runtime is not private")
    with tempfile.TemporaryDirectory(prefix="pa-receiver-emp-", dir=runtime) as directory:
        root = Path(directory)
        lock = os.open(runtime / "post-apollo-receiver-emp.lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            with pin_graph(runtime, root) as daemon:
                yield Graph({"PATH": "/usr/bin", "HOME": str(root), "XDG_CONFIG_HOME": str(root),
                             "XDG_RUNTIME_DIR": str(runtime), "PIPEWIRE_RUNTIME_DIR": str(root),
                             "PIPEWIRE_REMOTE": "pipewire-0", "LC_ALL": "C.UTF-8"}), daemon
        finally:
            os.close(lock)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("serial", type=int)
    parser.add_argument("node_id", type=int)
    args = parser.parse_args()
    def end(*_):
        raise KeyboardInterrupt
    signal.signal(signal.SIGTERM, end)
    signal.signal(signal.SIGINT, end)
    try:
        if not stat.S_ISFIFO(os.fstat(sys.stdin.fileno()).st_mode) or select.select([sys.stdin], [], [], 0)[0]:
            return 1
        with lease_graph() as (graph, daemon), EmpSeat(graph, args.serial, args.node_id,
                Path(os.environ["XDG_RUNTIME_DIR"]) / "post-apollo-px6" / "mix.json") as route:
            print(json.dumps({"state": "linked"}), flush=True)
            while not select.select([sys.stdin], [], [], .3)[0]:
                if exited(daemon) or not route.ready():
                    raise RuntimeError("Receiver EMP audio connection changed; re-seat to retry")
        return 0
    except KeyboardInterrupt:
        return 0
    except (OSError, ValueError, RuntimeError, KeyError, subprocess.SubprocessError) as error:
        print(json.dumps({"state": "failed", "message": str(error)[:150]}), flush=True)
        return 1


if __name__ == "__main__":
    sys.exit(main())
