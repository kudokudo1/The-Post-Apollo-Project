"""Real isolated playback stream and Receiver monitor; no host graph."""
from contextlib import ExitStack
import os
from pathlib import Path
import subprocess
import time

import test_socket_defined_audio_patch as witness
from receiver_emp_seated import EmpSeat, Graph, RECEIVER


def main():
    witness.assert_private_graph()
    graph = Graph(os.environ.copy())
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])
    app, control = "pa-patch-fixture-unassigned-app", witness.CONTROL
    with ExitStack() as stack:
        for name in (RECEIVER, control):
            witness.command("pw-cli", "create-node", "adapter",
                "{ factory.name=support.null-audio-sink "
                f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        source = runtime / "app.raw"
        witness.make_tone(source, 440, 660)
        witness.start(stack, witness.cat_args("-p", app), stdin=stack.enter_context(source.open("rb")))
        recordings = {}
        def wire(source, target, channel):
            a, b = source, target
            ports = witness.wait_for(lambda: p if all(k in (p := witness.key_to_ports()) for k in (a,b)) else None)
            witness.command("pw-link", str(ports[a]), str(ports[b]))
        for name in (RECEIVER, control):
            output = runtime / (name + ".pcm")
            recordings[name] = output
            capture = name + "-recorder"
            witness.start(stack, witness.cat_args("-r", capture), stdout=stack.enter_context(output.open("wb")))
            for channel in ("FL", "FR"):
                wire((name, "monitor_" + channel), (capture, "input_" + channel), channel)
        identifier = witness.eventually_endpoint(app)
        node_id, = [node["id"] for node in graph.snapshot() if witness.props(node).get("object.serial") == identifier.serial]
        def measure(name):
            time.sleep(.3)
            with recordings[name].open("rb") as f:
                f.seek(-19200, 2)
                return witness.measure(f.read(), (440,660))
        def quiet(name): assert max(measure(name)) < 150
        quiet(RECEIVER)
        with EmpSeat(graph, identifier.serial, node_id) as path:
            assert path.ready()
            assert min(measure(RECEIVER)) > 4500
            quiet(control)
        quiet(RECEIVER)
        for channel in ("FL","FR"):
            wire((app,"output_"+channel),(control,"playback_"+channel), channel)
        before = witness.links(witness.graph())
        witness.refuses(lambda: EmpSeat(graph, identifier.serial, node_id).__enter__())
        assert before == witness.links(witness.graph())
        assert min(measure(control)) > 4500
        quiet(RECEIVER)
        print("RECEIVER_EMP_SEATED_AUDIO_PASS", flush=True)


if __name__ == "__main__":
    main()
