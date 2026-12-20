#!/usr/bin/env python3
"""Live managed MPD + exact stereo wiring in the disposable graph only."""
import json
import os
from contextlib import ExitStack
from pathlib import Path
import subprocess
import time
import sys

import test_socket_defined_audio_patch as witness
from dedicated_hifi_gain import dedicated_config, CONFIG_NAME, SOCKET_NAME, DedicatedHifiGain
from dedicated_hifi_owner import strict_mpd_env, OwnedMpdBackend, OwnedLocalController
from hifi_deck_out import DECK_OUT, Graph, LibraryDeckOut, deck_bus, serial
from hifi_library_speaker_bridge import PrivateLibrarySpeakerBridge
from px6_speaker_mix import PREFIX, SpeakerMix
from px6_speaker_session import SpeakerOutput


def main(with_speaker=False):
    witness.assert_private_graph()
    graph = Graph(os.environ.copy())
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    witness.IN_NAMES = ("post_apollo_receiver_in_1", "post_apollo_receiver_in_2")
    selected = "pa-patch-fixture-explicit-speaker"
    destinations = (selected, witness.CONTROL) if with_speaker else (*witness.IN_NAMES, witness.CONTROL)

    class PrivateMix:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(witness.graph)
        command = staticmethod(witness.command)

    with ExitStack() as stack:
        for name in dict.fromkeys((*witness.IN_NAMES, *destinations)):
            witness.command("pw-cli", "create-node", "adapter",
                "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        bus, owner = stack.enter_context(deck_bus(graph))
        directory = runtime / "native-library"
        directory.mkdir(mode=0o700)
        (directory / "music").mkdir(); (directory / "playlists").mkdir()
        pcm = runtime / "library.raw"
        witness.make_tone(pcm, 440, 660)
        with witness.wave.open(str(directory / "music/library.wav"), "wb") as track:
            track.setparams((2, 2, witness.RATE, 0, "NONE", "not compressed"))
            track.writeframes(pcm.read_bytes())
        config = directory / CONFIG_NAME
        config.write_text(dedicated_config(directory, target=DECK_OUT))
        config.chmod(0o600)
        mpd = subprocess.Popen(["/usr/bin/mpd", "--no-daemon", str(config)],
                   env=strict_mpd_env(directory, serial(bus)),
                   stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
        stack.callback(lambda: (mpd.terminate(), mpd.wait(timeout=2)) if mpd.poll() is None else None)
        witness.wait_for((directory / SOCKET_NAME).is_socket)
        gain = DedicatedHifiGain(directory, mpd, target=DECK_OUT)
        backend = OwnedMpdBackend(gain)
        bridge = None
        if with_speaker:
            mix = stack.enter_context(SpeakerMix(session=PrivateMix()))
            speaker = stack.enter_context(SpeakerOutput(mix, witness.eventually_endpoint(selected).serial))
            bridge = PrivateLibrarySpeakerBridge(graph, mix, speaker)
        route = LibraryDeckOut(graph, bus, owner, mpd, speaker_bridge=bridge)
        stack.callback(route.unpatch)
        controller = OwnedLocalController(backend, gain, deck_out=route)

        def call(op, ok=True, **args):
            result = controller.request({"version": 1, "op": op, "args": args})
            assert result["ok"] == ok, result
            return result.get("result")

        backend.command("update")
        witness.wait_for(lambda: "file: library.wav" in backend.command("listall"))
        for name in destinations:
            target = runtime / (name + ".measured")
            witness.recordings[name] = target
            client = name + "-record"
            witness.start(stack, witness.cat_args("-r", client),
                stdout=stack.enter_context(target.open("wb")))
            for channel in ("FL", "FR"):
                keys = [(name, "monitor_" + channel), (client, "input_" + channel)]
                ports = witness.wait_for(lambda: p if all(k in (p := witness.key_to_ports()) for k in keys) else None)
                witness.command("pw-link", str(ports[keys[0]]), str(ports[keys[1]]))
        side = runtime / "unrelated.raw"
        witness.make_tone(side, 997, 997)
        tag = witness.UNRELATED
        witness.start(stack, witness.cat_args("-p", tag), stdin=stack.enter_context(side.open("rb")))
        for channel in ("FL", "FR"):
            keys = [(tag, "output_" + channel), (witness.CONTROL, "playback_" + channel)]
            ports = witness.wait_for(lambda: p if all(k in (p := witness.key_to_ports()) for k in keys) else None)
            witness.command("pw-link", str(ports[keys[0]]), str(ports[keys[1]]))

        # An unrelated stream on the default witness stays audible and must
        # neither be moved nor copied by the patch. Use its other test link to
        # simulate an already occupied Receiver socket before applying a patch.
        occupied_keys = [(tag, "output_FL"), (witness.IN_NAMES[0], "playback_FL")]
        inventory = witness.key_to_ports()
        old_pair = tuple(inventory[key] for key in occupied_keys)
        witness.command("pw-link", *(str(port) for port in old_pair))
        occupied_edges = witness.links(witness.graph())
        assert old_pair in occupied_edges.values()
        call("library_deck_out", ok=False, action="attach", socket="receiver:in-1", ticket="b"*32)
        assert witness.links(witness.graph()) == occupied_edges
        witness.command("pw-link", "-d", *(str(port) for port in old_pair))

        default_before = witness.command("pw-metadata", "-n", "default")
        a, b = "a"*32, "b"*32
        def patch(action, **fields):
            return call("library_deck_out", action=action, **fields)
        call("library_deck_out", ok=False, action="attach", socket="receiver:send-1", ticket=a)
        call("library_deck_out", ok=False, action="attach", socket="receiver:in-3", ticket=a)
        patch("attach", socket="receiver:in-1", ticket=a)
        assert route.state == "waiting" and backend.observe()["state"] == "stop"
        call("load", ref={"source":"local-mpd", "kind":"track", "id":"library.wav"})
        call("play")
        def linked():
            route.tick(force=True)
            return route.state == "linked"
        try:
            witness.wait_for(linked)
        except AssertionError:
            rows = [(x.get("id"), x.get("type"), witness.props(x)) for x in graph.snapshot()
                    if "post-apollo" in repr(witness.props(x)) and x.get("type").endswith((":Node", ":Client"))]
            raise AssertionError((route.state, rows))
        first_track = backend.observe().get("songid")
        if with_speaker:
            def amplitudes(name, freqs=(440, 660)):
                if route.lease:
                    patch("renew", ticket=route.lease)
                    route.tick(force=True)
                time.sleep(.35)
                with witness.recordings[name].open("rb") as audio:
                    audio.seek(-19200, 2)
                    return witness.measure(audio.read(), freqs)
            selected_full = amplitudes(selected)
            control_full = amplitudes(witness.CONTROL, (997, 997))
            assert min(selected_full) > 4500 and min(control_full) > 4500
            for strip, gain, muted in (("rec", 0, True), ("rad", 0, True)):
                mix.set_strip(strip, gain=gain, muted=muted)
            assert min(amplitudes(selected)) > min(selected_full) * .85
            mix.set_strip("lib", gain=.5)
            reduced = amplitudes(selected)
            assert all(150 < v < full * .85 for v, full in zip(reduced, selected_full))
            mix.set_strip("lib", muted=True)
            assert max(amplitudes(selected)) < 150
            assert min(amplitudes(witness.CONTROL, (997, 997))) > min(control_full) * .85
            mix.set_strip("lib", gain=1, muted=False)
            assert min(amplitudes(selected)) > 4500
            patch("release", ticket=a)
            assert max(amplitudes(selected)) < 150
            patch("attach", socket="receiver:in-2", ticket=b)
            witness.wait_for(linked)
            assert min(amplitudes(selected)) > 4500
            assert backend.observe().get("songid") == first_track
            witness.command("pw-cli", "destroy", str(speaker.dest[0]))
            route.tick(force=True)
            assert route.state == "lost"
            assert max(amplitudes(witness.CONTROL)) < 150
            assert default_before == witness.command("pw-metadata", "-n", "default")
            print("HIFI_NATIVE_LIBRARY_PX6_EXPLICIT_SPEAKER_PASS", flush=True)
            return
        witness.assert_signals(witness.IN_NAMES[0])
        patch("release", ticket=b)
        assert route.state == "linked"
        patch("release", ticket=a)
        witness.assert_signals(None)
        # A different app can even reach the silent internal sink without
        # contaminating the cable: this route forwards MPD itself, not its bus.
        for channel in ("FL", "FR"):
            ports = witness.key_to_ports()
            witness.command("pw-link", str(ports[tag, "output_" + channel]),
                            str(ports[DECK_OUT, "playback_" + channel]))
        patch("attach", socket="receiver:in-2", ticket=b)
        witness.wait_for(linked)
        witness.assert_signals(witness.IN_NAMES[1])
        assert backend.observe()["state"] == "play" and backend.observe().get("songid") == first_track
        route.deadline = time.monotonic() - 1
        route.tick()
        assert route.state == "expired"
        witness.assert_signals(None)
        assert default_before == witness.command("pw-metadata", "-n", "default")
        print("HIFI_NATIVE_LIBRARY_DECK_OUT_PASS", flush=True)


if __name__ == "__main__":
    main(sys.argv[1:] == ['--speaker'])
