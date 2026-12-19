"""Measure the authorized EMP route through the actual disposable PX-6 mix."""
from contextlib import ExitStack
import os
from pathlib import Path
import time

import test_socket_defined_audio_patch as witness
from receiver_emp_seated import EmpSeat, Graph, RECEIVER
from px6_speaker_mix import PREFIX, SpeakerMix
from px6_speaker_session import SpeakerOutput


def main():
    witness.assert_private_graph()
    graph = Graph(os.environ.copy())
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    control, selected = witness.CONTROL, "pa-patch-fixture-explicit-speaker"
    app = "pa-patch-fixture-unassigned-app"

    class PrivateMix:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(witness.graph)
        command = staticmethod(witness.command)

    with ExitStack() as stack:
        for name in (RECEIVER, control, selected):
            witness.command("pw-cli", "create-node", "adapter",
                "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        source = runtime / "app.raw"
        witness.make_tone(source, 440, 660)
        witness.start(stack, witness.cat_args("-p", app), stdin=stack.enter_context(source.open("rb")))
        recordings = {}

        def wire(source, target, channel):
            mapped = witness.wait_for(
                lambda: p if all(k in (p := witness.key_to_ports()) for k in (source, target)) else None)
            witness.command("pw-link", str(mapped[source]), str(mapped[target]))

        for name in (control, selected):
            output = runtime / (name + ".pcm")
            recordings[name] = output
            capture = name + "-recorder"
            witness.start(stack, witness.cat_args("-r", capture), stdout=stack.enter_context(output.open("wb")))
            for channel in ("FL", "FR"):
                wire((name, "monitor_" + channel), (capture, "input_" + channel), channel)

        identifier = witness.eventually_endpoint(app)
        node_id, = [x["id"] for x in graph.snapshot() if witness.props(x).get("object.serial") == identifier.serial]
        speaker = witness.eventually_endpoint(selected)

        def measure(name):
            time.sleep(.35)
            with recordings[name].open("rb") as audio:
                audio.seek(-19200, 2)
                return witness.measure(audio.read(), (440, 660))

        def quiet(name):
            value = measure(name)
            assert max(value) < 150, value

        with SpeakerMix(session=PrivateMix()) as mix, SpeakerOutput(mix, speaker.serial):
            mix._publish(output=str(speaker.serial))
            manifest = runtime / "mix.json"

            def patch():
                return EmpSeat(graph, identifier.serial, node_id, manifest, fixture=True)

            quiet(selected)
            with patch() as route:
                assert route.ready()
                audible = measure(selected)
                assert min(audible) > 4500, audible
                quiet(control)
                mix.set_strip("emp", gain=.5)
                reduced = measure(selected)
                assert all(150 < v < full * .85 for v, full in zip(reduced, audible)), (audible, reduced)
                mix.set_strip("emp", muted=True)
                quiet(selected)
                mix.set_strip("emp", gain=1, muted=False)
                assert min(measure(selected)) > 4500
            quiet(selected)
            quiet(control)
            with patch() as route:
                assert route.ready()
                speaker_id, = [x["id"] for x in graph.snapshot()
                               if witness.props(x).get("object.serial") == speaker.serial]
                witness.command("pw-cli", "destroy", str(speaker_id))
                witness.refuses(route.ready)
                quiet(control)
            for ch in ("FL", "FR"):
                wire((app, "output_" + ch), (control, "playback_" + ch), ch)
            before = witness.links(witness.graph())
            witness.refuses(lambda: patch().__enter__())
            assert before == witness.links(witness.graph())
            assert min(measure(control)) > 4500

        print("RECEIVER_EMP_EXPLICIT_SPEAKER_PASS", flush=True)


if __name__ == "__main__":
    main()
