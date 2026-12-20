"""Real isolated MPD Radio-shaped stereo witness; no radio provider/network or live player."""
from contextlib import ExitStack
import os
from pathlib import Path
import subprocess
import time

import test_socket_defined_audio_patch as fixture
from dedicated_hifi_gain import CONFIG_NAME, SOCKET_NAME, DECK_RADIO_OUTPUT_NAME, DedicatedHifiGain, dedicated_config
from dedicated_hifi_owner import strict_mpd_env
from dedicated_deck_radio_owner import DeckRadioMpdBackend
from hifi_deck_out import Graph, deck_bus, serial, stop
from hifi_radio_patch_private import PrivateRadioDeckOut, RADIO_DECK_OUT
from px6_speaker_mix import PREFIX, SpeakerMix
from px6_speaker_session import SpeakerOutput


def main():
    fixture.assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    graph = Graph(os.environ.copy())
    selected, sentinel = "pa-fixture-radio-speaker", "pa-fixture-radio-sentinel"

    class Session:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(fixture.graph)
        command = staticmethod(fixture.command)

    def wire(a, b, ch):
        keys = [(a[0], a[1] + ch), (b[0], b[1] + ch)]
        mapping = fixture.wait_for(lambda: ports if all(k in (ports := fixture.key_to_ports()) for k in keys) else None)
        fixture.command("pw-link", *(str(mapping[k]) for k in keys))

    def provision(name, priority=0):
        fixture.command("pw-cli", "create-node", "adapter",
            "{ factory.name=support.null-audio-sink "
            f"node.name={name} media.class=Audio/Sink priority.session={priority} object.linger=true audio.position=[ FL FR ] }}")

    with ExitStack() as stack:
        provision(sentinel, 2000)
        for name in ("post_apollo_receiver_in_1", "post_apollo_receiver_in_2", selected):
            provision(name)
        elected = fixture.eventually_endpoint(selected)
        bus, owner = stack.enter_context(deck_bus(graph, bus_name=RADIO_DECK_OUT))
        root = runtime / "radio-fixture"
        root.mkdir(mode=0o700)
        (root / "music").mkdir()
        (root / "playlists").mkdir()
        source = runtime / "radio.raw"
        fixture.make_tone(source,440,660)
        with fixture.wave.open(str(root / "music/tuner.wav"), "wb") as track:
            track.setparams((2,2,fixture.RATE,0,"NONE","not compressed"))
            track.writeframes(source.read_bytes())
        config = root / CONFIG_NAME
        config.write_text(dedicated_config(root,target=RADIO_DECK_OUT,output_name=DECK_RADIO_OUTPUT_NAME))
        config.chmod(0o600)
        mpd = subprocess.Popen(["/usr/bin/mpd","--no-daemon",str(config)],
            env=strict_mpd_env(root, serial(bus),output_name=DECK_RADIO_OUTPUT_NAME),
            stdin=subprocess.DEVNULL,stdout=subprocess.DEVNULL)
        stack.callback(stop,mpd)
        fixture.wait_for((root / SOCKET_NAME).is_socket)
        backend = DeckRadioMpdBackend(DedicatedHifiGain(root,mpd,target=RADIO_DECK_OUT,
                                                       output_name=DECK_RADIO_OUTPUT_NAME))
        backend.command("update")
        fixture.wait_for(lambda: "file: tuner.wav" in backend.command("listall"))
        recordings = {}
        for name in (selected,sentinel):
            path = runtime / (name + ".pcm")
            recordings[name] = path
            client = name + "-monitor"
            fixture.start(stack,fixture.cat_args("-r",client),stdout=stack.enter_context(path.open("wb")))
            for ch in ("FL","FR"):
                wire((name,"monitor_"),(client,"input_"),ch)
        side = runtime / "side.raw"
        fixture.make_tone(side,997,1199)
        other = "pa-fixture-sentinel-audio"
        fixture.start(stack,fixture.cat_args("-p",other),stdin=stack.enter_context(side.open("rb")))
        for ch in ("FL","FR"):
            wire((other,"output_"),(sentinel,"playback_"),ch)

        with SpeakerMix(session=Session()) as mix, SpeakerOutput(mix,elected.serial) as speaker:
            route = PrivateRadioDeckOut(graph,bus,owner,mpd,mix=mix,speaker=speaker)
            stack.callback(route.unpatch)
            baseline = fixture.command("pw-metadata","-n","default")
            backend.command("add","tuner.wav")
            backend.command("single","1")
            backend.command("play")
            played = backend.observe().get("songid")

            def seat(receiver,ticket):
                route.seat_radio(source="hifi:deck-out",receiver=receiver,send="receiver:send-2",
                                 strip="px6:rad-in",speaker_serial=elected.serial,ticket=ticket)
                def seated():
                    route.tick(force=True)
                    return route.state == "linked"
                fixture.wait_for(seated)

            def level(name, freqs=(440,660)):
                if route.lease:
                    route.renew(route.lease)
                    route.tick(force=True)
                original = recordings[name].stat().st_size
                fixture.wait_for(lambda: recordings[name].stat().st_size > original + 70000)
                with recordings[name].open("rb") as capture:
                    capture.seek(-19200,2)
                    return fixture.measure(capture.read(),freqs)

            seat("receiver:in-1","a"*32)
            full = level(selected)
            assert min(full) > 4500
            mix.set_strip("lib",gain=0,muted=True)
            assert min(level(selected)) > 4500
            mix.set_strip("rad",gain=.5)
            assert all(150 < val < orig*.85 for val,orig in zip(level(selected),full))
            mix.set_strip("rad",muted=True)
            assert max(level(selected)) < 150
            assert min(level(sentinel, (997,1199))) > 4500
            mix.set_strip("rad",gain=1,muted=False)
            route.unseat_radio("a"*32)
            assert max(level(selected)) < 150
            seat("receiver:in-2","b"*32)
            assert min(level(selected)) > 4500
            assert backend.observe().get("songid") == played
            fixture.command("pw-cli","destroy",str(speaker.dest[0]))
            route.tick(force=True)
            assert route.state == "lost"
            assert max(level(sentinel)) < 150
            assert fixture.command("pw-metadata","-n","default") == baseline
    print("HIFI_NATIVE_RADIO_PX6_EXPLICIT_SPEAKER_PASS",flush=True)


if __name__ == "__main__":
    main()
