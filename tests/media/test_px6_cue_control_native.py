"""Optional native, hardware-free CUE witness. Invoke through the isolated runner."""
from contextlib import ExitStack
import os
import json
import socket
from pathlib import Path
import time

import test_socket_defined_audio_patch as harness
from hifi_deck_out import Graph
from px6_cue_private import OwnedCue
from px6_cue_control import CueControl
from px6_speaker_mix import PREFIX, STRIPS, SpeakerMix
from px6_speaker_session import LIVE_PREFIX, SpeakerOutput


def main():
    harness.assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    main_name, cue_name = "pa-fixture-main-out", "pa-fixture-cue-out"

    class SyntheticHardwareGraph(Graph):
        def snapshot(self):
            data = super().snapshot()
            for i, name in enumerate((main_name, cue_name), 100000000):
                matches = [r for r in data if harness.props(r).get("node.name") == name]
                if matches:
                    assert all(row.get("id") != i for row in data)
                    matches[0]["info"]["props"]["device.id"] = i
                    data.append({"id": i, "type": "PipeWire:Interface:Device",
                                 "info": {"props": {"device.api": "alsa"}}})
            return data

    graph = SyntheticHardwareGraph(os.environ.copy())

    snapshot = graph.snapshot
    class Session:
        fixture = False
        prefix = LIVE_PREFIX
        directory = runtime
        graph = staticmethod(snapshot)
        command = staticmethod(harness.command)

    def wire(source, target, ch):
        ids = [(source[0], source[1] + ch), (target[0], target[1] + ch)]
        mapping = harness.wait_for(lambda: p if all(i in (p := harness.key_to_ports()) for i in ids) else None)
        harness.command("pw-link", str(mapping[ids[0]]), str(mapping[ids[1]]))

    with ExitStack() as stack:
        for name in (main_name, cue_name):
            harness.command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                            f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        main_endpoint, cue_endpoint = [harness.eventually_endpoint(name) for name in (main_name, cue_name)]
        recordings = {}
        for name in (main_name, cue_name):
            path = runtime / (name + ".raw")
            recordings[name] = path
            client = name + "-witness"
            harness.start(stack, harness.cat_args("-r", client), stdout=stack.enter_context(path.open("wb")))
            for ch in ("FL","FR"):
                wire((name, "monitor_"), (client, "input_"), ch)
        sources = [(440, 660), (997, 1199)]
        with SpeakerMix(session=Session(),insert_targets=STRIPS+("main",) if os.environ.get("PA_TEST_INSERT_ALL")=="1" else ()) as mix, SpeakerOutput(mix, main_endpoint.serial) as main_out:
            for strip, frequencies in zip(("lib","rec"), sources):
                path = runtime / (strip + ".raw")
                harness.make_tone(path, *frequencies)
                client = "pa-fixture-cue-source-" + strip
                harness.start(stack, harness.cat_args("-p", client), stdin=stack.enter_context(path.open("rb")))
                for ch in ("FL", "FR"):
                    wire((client, "output_"), (mix.input_name(strip), "playback_"), ch)

            def measure(name, frequencies):
                old = recordings[name].stat().st_size
                time.sleep(.18)
                harness.wait_for(lambda: recordings[name].stat().st_size > old + 30000)
                with recordings[name].open("rb") as capture:
                    capture.seek(-19200, 2)
                    return harness.measure(capture.read(), frequencies)

            def cue(source, tracks=()):
                return OwnedCue(graph, mix, main_out, output_serial=cue_endpoint.serial,
                                  source=source, tracks=tracks)

            default_before = harness.command("pw-metadata", "-n", "default")
            with cue("tracks", ("library",)) as route:
                assert min(measure(main_name, sources[1])) > 1500
                full = measure(cue_name, sources[0])
                assert min(full) > 1500 and max(measure(cue_name, sources[1])) < 150
                route.set_level(.5)
                reduced = measure(cue_name, sources[0])
                assert all(150 < v < before * .85 for v,before in zip(reduced, full))
                mix.set_strip("lib", muted=True)
                assert max(measure(main_name, sources[0])) < 150
                assert min(measure(cue_name, sources[0])) > 150
                mix.set_strip("lib", muted=False)
            assert max(measure(cue_name, sources[0])) < 150
            with CueControl(graph, mix, main_out) as service:
                def command(sock, serial, endpoint="px6:cue-out"):
                    sock.connect(str(service.path))
                    sock.send(json.dumps({"socket":endpoint,"monitor":"px6:cue-monitor-in","ticket":"a"*32,"outputSerial":int(serial),
                                          "source":"main","tracks":[],"level":1}).encode())
                    service.tick()
                    return json.loads(sock.recv(2048))

                with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as bad:
                    assert not command(bad, cue_endpoint.serial, "px6:aux-out")["ok"]
                with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as reverse:
                    assert not command(reverse, main_endpoint.serial)["ok"]
                with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as attached:
                    assert command(attached, cue_endpoint.serial)["ok"]
                    assert service.route is not None
                    assert min(measure(cue_name, sources[0])) > 1500
                    assert min(measure(cue_name, sources[1])) > 1500
                service.tick()
                assert service.route is None
                assert max(measure(cue_name, sources[0])) < 150
                assert min(measure(main_name, sources[0])) > 1500
                with socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET) as attached:
                    assert command(attached, cue_endpoint.serial)["ok"]
                    output, = [x for x in graph.snapshot() if x["type"].endswith(":Node")
                               and harness.props(x).get("object.serial") == cue_endpoint.serial]
                    harness.command("pw-cli", "destroy", str(output["id"]))
                    service.tick()
                    assert service.route is None
                    assert min(measure(main_name, sources[0])) > 1500
                assert default_before == harness.command("pw-metadata", "-n", "default")
    print("PX6_OWNED_CUE_LEASE_NATIVE_PASS", flush=True)


if __name__ == "__main__":
    main()
