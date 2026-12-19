#!/usr/bin/env python3
"""Isolated PipeWire witness. Use the private graph launcher, never a real mic."""
from contextlib import ExitStack
import os
from pathlib import Path
import time

from test_socket_defined_audio_patch import (
    cat_args, eventually_endpoint, make_tone, measure, refuses, start, wait_for,
)
from media_deck_patch import assert_private_graph, command, graph, props
from px6_speaker_mix import SpeakerMix, signature
from px6_speaker_session import LIVE_PREFIX, SpeakerOutput
from px7_live_feed import LiveFeed, PREFIX, exact_mic


def main():
    assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    mono = os.environ.get("PA_PX7_LIVE_TEST_MONO") == "1"
    frequencies = (530, 530 if mono else 751)
    mapping = "[ MONO ]" if mono else "[ FL FR ]"

    class FixtureSession:
        fixture = True
        prefix = LIVE_PREFIX
        directory = runtime
        graph = staticmethod(graph)
        command = staticmethod(command)

    session = FixtureSession()

    def sink(name):
        command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        return eventually_endpoint(name)

    unrelated = sink("pa-patch-fixture-px7-unrelated-default")
    dest = sink("pa-patch-fixture-px7-selected-speaker")
    drive = sink("pa-patch-fixture-px7-synthetic-mic-drive")
    candidate = "pa-patch-fixture-px7-synthetic-mic"
    default_node = next(row["id"] for row in graph() if props(row).get("object.serial") == unrelated.serial)
    command("wpctl", "set-default", str(default_node))
    before = command("wpctl", "inspect", "@DEFAULT_AUDIO_SINK@").splitlines()[0]
    before_gain = command("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@")
    tone = runtime / "px7-microphone-tone.raw"
    make_tone(tone, *frequencies)
    with ExitStack() as scope:
        source = start(scope, ["pw-loopback", "-n", candidate, "-m", mapping,
                               "-C", str(drive.serial), "-i", "{ stream.capture.sink=true }",
                               "-o", "{ media.class=Audio/Source node.virtual=false priority.session=0 "
                               f"node.name={candidate} }}"])
        mic = eventually_endpoint(candidate)
        refuses(lambda: exact_mic(graph(), mic.serial, fixture=False))
        playback = cat_args("--playback", "pa-patch-fixture-px7-feeding-test-tone")
        playback[playback.index("--target") + 1] = str(drive.serial)
        start(scope, playback, stdin=scope.enter_context(tone.open("rb")))
        for item in (dest, unrelated):
            monitor = cat_args("--record", item.name + "-observer")
            monitor[monitor.index("--target") + 1] = str(item.serial)
            monitor[monitor.index("-P") + 1] = ("{ node.name=" + item.name
                                                + "-observer stream.capture.sink=true }")
            start(scope, monitor, stdout=scope.enter_context((runtime / item.name).open("wb")))

        def level(item):
            output = runtime / item.name
            time.sleep(.23)
            start_at = output.stat().st_size
            wait_for(lambda: output.stat().st_size - start_at > 20500)
            with output.open("rb") as witness:
                witness.seek(start_at - start_at % 4)
                return measure(witness.read(19200), frequencies)

        def routes():
            return [row for row in graph() if str(props(row).get("node.name", "")).startswith(PREFIX)]

        with SpeakerMix(session=session) as mix, SpeakerOutput(mix, dest.serial):
            mix._publish(output=str(dest.serial))
            refuses(lambda: LiveFeed(session, mic.serial).__enter__())
            assert not routes()
            mix.set_strip("rec", muted=True)
            refuses(lambda: LiveFeed(session, mic.serial + 20000).__enter__())
            with LiveFeed(session, mic.serial) as feed:
                assert feed.ready()
                assert max(level(dest)) < 350
                assert max(level(unrelated)) < 350
                mix.set_strip("rec", muted=False)
                assert min(level(dest)) > 3000
                assert max(level(unrelated)) < 350
                mix.set_strip("rec", muted=True)
                assert max(level(dest)) < 350
            assert not routes()
            with LiveFeed(session, mic.serial) as feed:
                assert feed.ready()
                SpeakerMix._stop(source)
                wait_for(lambda: not any(props(row).get("object.serial") == mic.serial for row in graph()))
                refuses(feed.ready)
            assert not routes()
            assert command("wpctl", "inspect", "@DEFAULT_AUDIO_SINK@").splitlines()[0] == before
            assert command("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@") == before_gain
    print("PX7 LIVE MIC / MUTED AT START / EXACT PX6 REC / DEFAULT SILENT / DISCONNECT CLOSED", mapping)


if __name__ == "__main__":
    main()
