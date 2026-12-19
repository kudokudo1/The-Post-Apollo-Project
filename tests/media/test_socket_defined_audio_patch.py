#!/usr/bin/env python3
"""Native proof: replay and an owned Hi-Fi player patched to Receiver inputs."""
from __future__ import annotations

import array
from contextlib import ExitStack
import math
import os
from pathlib import Path
import subprocess
import sys
import time
import wave

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "scripts" / "audio"))
sys.path.insert(0, str(root / "scripts" / "media"))
from dedicated_hifi_gain import DedicatedHifiGain, dedicated_config, CONFIG_NAME, SOCKET_NAME
from dedicated_hifi_owner import OwnedLocalController, OwnedMpdBackend, strict_mpd_env
from media_deck_patch import (Cable, Endpoint, StereoPatchbay, assert_private_graph,
                              command, graph, links, match, props, read_sockets)

RATE = 48_000
IN_NAMES = ("pa-patch-fixture-1", "pa-patch-fixture-2")
CONTROL = "pa-patch-fixture-default"
REPLAY = "pa-patch-fixture-replay"
DECK_OUT = "pa-patch-fixture-deck-out"
UNRELATED = "pa-patch-fixture-unrelated"
recordings: dict[str, Path] = {}


def exact_endpoint(name):
    [item] = [x for x in graph() if x["type"].endswith(":Node")
              and props(x).get("node.name") == name]
    return Endpoint(name, props(item)["object.serial"])


def wait_for(fn, timeout=3):
    until = time.monotonic() + timeout
    while True:
        result = fn()
        if result:
            return result
        if time.monotonic() >= until:
            raise AssertionError("native audio witness timed out")
        time.sleep(.05)


def eventually_endpoint(name):
    def lookup():
        try:
            return exact_endpoint(name)
        except ValueError:
            return None
    return wait_for(lookup)


def key_to_ports():
    nodes = {x["id"]: props(x).get("node.name") for x in graph()
             if x["type"].endswith(":Node")}
    return {(nodes.get(props(x).get("node.id")), props(x).get("port.name")): x["id"]
            for x in graph() if x["type"].endswith(":Port")}


def make_tone(path, left, right):
    one_sec = array.array("h")
    for sample in range(RATE):
        one_sec.extend((round(9000 * math.sin(2 * math.pi * left * sample / RATE)),
                        round(8000 * math.sin(2 * math.pi * right * sample / RATE))))
    with path.open("wb") as f:
        for _ in range(18):
            one_sec.tofile(f)


def start(stack, args, stdin=None, stdout=subprocess.DEVNULL):
    process = subprocess.Popen(args, stdin=stdin, stdout=stdout,
                               stderr=subprocess.DEVNULL,
                               env=os.environ.copy())
    def stop():
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=1)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=1)
    stack.callback(stop)
    return process


def cat_args(mode, name):
    return ["pw-cat", mode, "-a", "--rate", str(RATE), "--channels", "2",
            "--channel-map", "stereo", "--format", "s16", "--target", "0",
            "-P", "{ node.name=" + name + " }", "-"]


def measure(chunks, frequencies):
    values = array.array("h", chunks)
    assert len(values) >= 9000
    scores = []
    for channel, frequency in enumerate(frequencies):
        wave = values[channel::2]
        angle = (2 * math.pi * frequency / RATE)
        cosine = sum(value * math.cos(angle * i) for i, value in enumerate(wave))
        sine = sum(value * math.sin(angle * i) for i, value in enumerate(wave))
        scores.append(2 * math.hypot(cosine, sine) / len(wave))
    return tuple(scores)


def snapshot_levels():
    # Wait out PipeWire's buffers and read only packets from the new patch state.
    time.sleep(.28)
    starts = {name: path.stat().st_size for name, path in recordings.items()}
    wait_for(lambda: all(path.stat().st_size - starts[name] >= 22000
                         for name, path in recordings.items()))
    out = {}
    for name, path in recordings.items():
        with path.open("rb") as f:
            f.seek(starts[name])
            data = f.read(19200)
        out[name] = measure(data, (440, 660)) + measure(data, (997, 997))
    return out


def assert_signals(want):
    all_levels = snapshot_levels()
    for name in (*IN_NAMES, CONTROL):
        l, r, u1, u2 = all_levels[name]
        if name == want:
            assert min(l, r) > 4500, (name, all_levels)
        else:
            assert max(l, r) < 200, (name, all_levels)
        if name == CONTROL:
            assert min(u1, u2) > 4500, (name, all_levels)
        else:
            assert max(u1, u2) < 200, (name, all_levels)
    print("PATCH_AUDIO", want, {name: tuple(round(v) for v in row)
                               for name, row in all_levels.items()}, flush=True)


def refuses(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError("invalid patch was accepted")


def start_library(stack, runtime):
    directory = runtime / "library"
    directory.mkdir(mode=0o700)
    (directory / "music").mkdir()
    (directory / "playlists").mkdir()
    pcm = runtime / "library-tone.raw"
    make_tone(pcm, 440, 660)
    with wave.open(str(directory / "music" / "library.wav"), "wb") as track:
        track.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
        track.writeframes(pcm.read_bytes())
    config = directory / CONFIG_NAME
    config.write_text(dedicated_config(directory, target=DECK_OUT))
    config.chmod(0o600)
    target = eventually_endpoint(DECK_OUT)
    child = subprocess.Popen(["/usr/bin/mpd", "--no-daemon", str(config)],
                             env=strict_mpd_env(directory, target.serial),
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL)
    def stop():
        if child.poll() is None:
            child.terminate()
            child.wait(timeout=2)
    stack.callback(stop)
    wait_for((directory / SOCKET_NAME).is_socket)
    gain = DedicatedHifiGain(directory, child, target=DECK_OUT)
    backend = OwnedMpdBackend(gain)
    backend.command("update")
    wait_for(lambda: "file: library.wav" in backend.command("listall"))
    controller = OwnedLocalController(backend, gain)
    def call(op, **args):
        response = controller.request({"version": 1, "op": op, "args": args})
        assert response["ok"], response
        return response["result"]
    call("load", ref={"source": "local-mpd", "kind": "track", "id": "library.wav"})
    call("play")
    wait_for(lambda: backend.observe()["state"] == "play")
    return backend


def main():
    assert_private_graph()
    sockets = read_sockets()
    assert match(sockets, "receiver:in-4", "px7:replay-out") == Cable(
        sockets["px7:replay-out"], sockets["receiver:in-4"])
    assert all(f"receiver:in-{i}" not in sockets for i in (5, 6, 7))
    for i in (1, 2, 3):
        refuses(lambda: match(sockets, "px7:replay-out", f"receiver:send-{i}"))
    refuses(lambda: match(sockets, "receiver:in-2", "receiver:in-1"))
    refuses(lambda: match(sockets, "px6:system-monitor", "px7:replay-out"))
    refuses(lambda: match(sockets, "px7:replay-out", "hifi:deck-out"))

    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    with ExitStack() as stack:
        for name in (*IN_NAMES, CONTROL, DECK_OUT):
            command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                    f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        default = eventually_endpoint(CONTROL)
        # This is the disposable test session, not the user's output.
        node_id = next(x["id"] for x in graph() if props(x).get("object.serial") == default.serial)
        command("wpctl", "set-default", str(node_id))

        for name, hz in ((REPLAY, (440, 660)), (UNRELATED, (997, 997))):
            path = runtime / (name + ".raw")
            make_tone(path, *hz)
            start(stack, cat_args("-p", name), stdin=stack.enter_context(path.open("rb")))

        for name in (*IN_NAMES, CONTROL):
            recording = runtime / (name + ".measured")
            recordings[name] = recording
            client = name + "-record"
            start(stack, cat_args("-r", client), stdout=stack.enter_context(recording.open("wb")))
            def recording_ports():
                p = key_to_ports()
                items = [(name, "monitor_" + channel) for channel in ("FL", "FR")] + [
                    (client, "input_" + channel) for channel in ("FL", "FR")]
                return p if all(key in p for key in items) else None
            p = wait_for(recording_ports)
            for channel in ("FL", "FR"):
                command("pw-link", str(p[name, "monitor_" + channel]),
                        str(p[client, "input_" + channel]))
        p = key_to_ports()
        for channel in ("FL", "FR"):
            command("pw-link", str(p[UNRELATED, "output_" + channel]),
                    str(p[CONTROL, "playback_" + channel]))

        unchanged = links(graph())
        replay = eventually_endpoint(REPLAY)
        board = StereoPatchbay({
            "px7:replay-out": replay,
            "receiver:in-1": eventually_endpoint(IN_NAMES[0]),
            "receiver:in-2": eventually_endpoint(IN_NAMES[1]),
        })
        assert_signals(None)
        refuses(lambda: board.attach("wire", "px7:replay-out", "receiver:in-3"))
        stale = StereoPatchbay({
            "px7:replay-out": Endpoint(replay.name, replay.serial + 1),
            "receiver:in-1": eventually_endpoint(IN_NAMES[0]),
        })
        refuses(lambda: stale.attach("wire", "px7:replay-out", "receiver:in-1"))
        assert links(graph()) == unchanged
        board.attach("same cable", "px7:replay-out", "receiver:in-1")
        assert_signals(IN_NAMES[0])
        refuses(lambda: board.attach("other wire", "receiver:in-2", "px7:replay-out"))
        board.detach("same cable")
        assert links(graph()) == unchanged
        board.attach("same cable", "receiver:in-2", "px7:replay-out")
        assert_signals(IN_NAMES[1])
        board.detach("same cable")
        assert links(graph()) == unchanged
        assert_signals(None)
        print("PORT_AGNOSTIC_STEREO_PATCH_PASS", flush=True)

        player = start_library(stack, runtime)
        deck_out = eventually_endpoint(DECK_OUT)
        deck_board = StereoPatchbay({
            "hifi:deck-out": deck_out,
            "receiver:in-1": eventually_endpoint(IN_NAMES[0]),
            "receiver:in-2": eventually_endpoint(IN_NAMES[1]),
            "receiver:in-4": deck_out,
        })
        refuses(lambda: deck_board.attach("loop", "hifi:deck-out", "receiver:in-4"))
        before = player.observe()
        old_queue = player.queue()
        assert_signals(None)
        deck_board.attach("deck cable", "hifi:deck-out", "receiver:in-1")
        assert_signals(IN_NAMES[0])
        deck_board.detach("deck cable")
        deck_board.attach("deck cable", "receiver:in-2", "hifi:deck-out")
        assert_signals(IN_NAMES[1])
        deck_board.detach("deck cable")
        assert_signals(None)
        after = player.observe()
        assert after["state"] == "play" and after["current"]["queueId"] == before["current"]["queueId"]
        assert player.queue() == old_queue
        print("OWNED_LIBRARY_STABLE_DECK_OUT_PASS", flush=True)


if __name__ == "__main__":
    main()
