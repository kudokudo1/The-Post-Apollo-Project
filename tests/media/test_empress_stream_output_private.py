#!/usr/bin/env python3
"""Two fake Pulse apps in a disposable graph, no changes to any default."""
from contextlib import ExitStack
import os
from pathlib import Path
import time

from test_socket_defined_audio_patch import cat_args, eventually_endpoint, make_tone, measure, refuses, start, wait_for
from media_deck_patch import assert_private_graph, command, graph
from empress_stream_output import StreamOutputs
from px6_speaker_mix import SpeakerMix


def main():
    assert_private_graph()
    runtime_root = Path(os.environ["XDG_RUNTIME_DIR"])

    class Fixture:
        fixture = True
        runtime = runtime_root
        graph = staticmethod(graph)
        command = staticmethod(command)

    def sink(name):
        command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        return eventually_endpoint(name)

    old = sink("pa-patch-fixture-empress-original")
    new = sink("pa-patch-fixture-empress-chosen")
    route = StreamOutputs(Fixture())
    default_name = command("pactl", "--server", route.address, "get-default-sink").strip()
    if default_name == new.name:
        old, new = new, old
    assert default_name == old.name
    default = lambda: command("wpctl", "inspect", "@DEFAULT_AUDIO_SINK@").splitlines()[0]
    default_before = default()
    volume_before = command("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@")
    signals = {"PrivateBrave": (530, 750), "UnrelatedPlayer": (970, 1170)}
    with ExitStack() as scope:
        processes, serials = {}, {}
        for app, frequencies in signals.items():
            wav = runtime_root / (app + ".raw")
            make_tone(wav, *frequencies)
            options = ["--property=application.id=com.brave.PrivateFixture"] if app == "PrivateBrave" else []
            processes[app] = start(scope, ["pacat", "--playback", "--raw", "--rate=48000", "--channels=2",
                "--format=s16le", "--client-name=" + app, "--stream-name=" + app, "--device=" + old.name,
                *options, str(wav)])
            def find():
                return next((item["index"] for item in route.pulse("sink-inputs")
                             if item.get("properties", {}).get("media.name") == app), None)
            serials[app] = wait_for(find)
        for output in (old, new):
            witness = cat_args("--record", output.name + "-observer")
            witness[witness.index("--target") + 1] = str(output.serial)
            witness[witness.index("-P")+1] = "{ node.name=" + output.name + "-observer stream.capture.sink=true }"
            start(scope, witness, stdout=scope.enter_context((runtime_root / output.name).open("wb")))

        def level(output, app):
            path = runtime_root / output.name
            time.sleep(.18)
            pos = path.stat().st_size
            wait_for(lambda: path.stat().st_size - pos > 20500)
            with path.open("rb") as data:
                data.seek(pos - pos % 4)
                return measure(data.read(19200), signals[app])

        brave, other = (serials[x] for x in signals)
        assert min(level(old, "PrivateBrave")) > 3500
        assert min(level(old, "UnrelatedPlayer")) > 3500
        assert max(level(new, "PrivateBrave")) < 300
        current, choices, scope_key, restore = route.state(brave)
        assert scope_key == ("application.id", "com.brave.PrivateFixture") and restore is None
        assert current == old.serial and str(new.serial) in {item["serial"] for item in choices}
        pin = ":".join(scope_key)
        refuses(lambda: route.move(brave, new.serial, old.serial + 200, pin))
        refuses(lambda: route.move(brave, new.serial + 999, old.serial, pin))
        refuses(lambda: route.move(brave, new.serial, old.serial, "application.id:other.app.fixture"))
        assert route.state(brave)[0] == old.serial
        refuses(lambda: route.move(other, new.serial, old.serial, pin))
        confirmed, remember = route.move(brave, new.serial, old.serial, pin)
        assert confirmed == new.serial
        print("PRIVATE REMEMBER POLICY", remember, flush=True)
        assert next(item["sink"] for item in route.pulse("sink-inputs") if item["index"] == other) == old.serial
        assert min(level(new, "PrivateBrave")) > 3500
        assert max(level(old, "PrivateBrave")) < 300
        assert min(level(old, "UnrelatedPlayer")) > 3500
        assert max(level(new, "UnrelatedPlayer")) < 300
        SpeakerMix._stop(processes["PrivateBrave"])
        wait_for(lambda: not any(item.get("index") == brave for item in route.pulse("sink-inputs")))
        refuses(lambda: route.move(brave, old.serial, new.serial, pin))
        assert next(item["sink"] for item in route.pulse("sink-inputs") if item["index"] == other) == old.serial
        assert default() == default_before
        assert command("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@") == volume_before
        state = Path(os.environ["XDG_STATE_HOME"]) / "wireplumber" / "stream-properties"
        assert state.exists() and any(new.name in line for line in state.read_text().splitlines()
                                      if "com.brave.PrivateFixture" in line)
        # Same app identity, fresh stream, no explicit target. The system
        # restores the chosen per-app output rather than the default.
        start(scope, ["pacat", "--playback", "--raw", "--rate=48000", "--channels=2", "--format=s16le",
                      "--client-name=PrivateBrave", "--stream-name=PrivateBrave",
                      "--property=application.id=com.brave.PrivateFixture", str(runtime_root / "PrivateBrave.raw")])
        def restarted():
            return next((item for item in route.pulse("sink-inputs")
                         if item.get("properties", {}).get("media.name") == "PrivateBrave"
                         and item.get("index") != brave and item.get("sink") is not None), None)
        wait_for(lambda: (fresh := restarted()) and fresh["sink"] == new.serial)
        assert next(item["sink"] for item in route.pulse("sink-inputs") if item["index"] == other) == old.serial
        assert default() == default_before

    print("EMPRESS STREAM MOVE / EXACT SERIAL / NO MIRROR / OTHER APP AND DEFAULT UNCHANGED / STALE SOURCE REFUSED / SAME APP REMEMBERS DESTINATION")


if __name__ == "__main__":
    main()
