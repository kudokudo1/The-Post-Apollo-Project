from contextlib import ExitStack
import os
from pathlib import Path
import time

import test_socket_defined_audio_patch as f
from media_deck_patch import Socket, StereoPatchbay, read_sockets
from px6_speaker_mix import PREFIX, SpeakerMix

def main():
    f.assert_private_graph()
    runtime = Path(os.environ["XDG_RUNTIME_DIR"])

    class Session:
        fixture = True
        prefix = PREFIX
        directory = runtime
        graph = staticmethod(f.graph)
        command = staticmethod(f.command)

    def wire(source, target):
        for ch in ("FL", "FR"):
            ids = [(source[0], source[1] + ch), (target[0], target[1] + ch)]
            mapping = f.wait_for(lambda: p if all(i in (p := f.key_to_ports()) for i in ids) else None)
            f.command("pw-link", str(mapping[ids[0]]), str(mapping[ids[1]]))

    frequencies = (440, 660)
    tone = runtime / "lib.raw"
    f.make_tone(tone, *frequencies)
    labels = ("px7:patch-1", "fixture:second-in", "fixture:other-in")
    names = dict(zip(labels, [PREFIX + x for x in ("record-in", "second-in", "other-in")]))
    with ExitStack() as stack, SpeakerMix(session=Session()) as mix:
        recordings = {}
        for label, name in names.items():
            f.command("pw-cli", "create-node", "adapter", "{ factory.name=support.null-audio-sink "
                      f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
            path = recordings[label] = runtime / (name + ".raw")
            client = name + "-read"
            f.start(stack, f.cat_args("-r", client), stdout=stack.enter_context(path.open("wb")))
            wire((name, "monitor_"), (client, "input_"))
        source = PREFIX + "original-take"
        f.start(stack, f.cat_args("-p", source), stdin=stack.enter_context(tone.open("rb")))
        wire((source, "output_"), (mix.input_name("lib"), "playback_"))
        sockets = read_sockets()
        for label in labels[1:]:
            sockets[label] = Socket(label, "in", "stereo", label)
        output = "px6:main-mix-out"
        patch = StereoPatchbay({output: mix.mix_endpoint(),
            **{label: f.eventually_endpoint(name) for label, name in names.items()},
            "px6:lib-in": f.eventually_endpoint(mix.input_name("lib"))}, sockets=sockets)
        patch.attach("recorder", output, labels[0])
        patch.attach("second-listener", labels[1], output)

        def measure(label):
            path = recordings[label]
            before = path.stat().st_size
            time.sleep(.18)
            f.wait_for(lambda: path.stat().st_size > before + 30000)
            with path.open("rb") as audio:
                audio.seek(-19200, 2)
                return f.measure(audio.read(), frequencies)

        assert min(measure(labels[0])) > 1500 and min(measure(labels[1])) > 1500
        assert max(measure(labels[2])) < 150
        mix.set_strip("lib", muted=True)
        assert max(measure(labels[0])) < 150 and max(measure(labels[1])) < 150
        mix.set_strip("lib", muted=False)
        patch.detach("recorder")
        assert max(measure(labels[0])) < 150 and min(measure(labels[1])) > 1500
        try:
            patch.attach("feedback", output, "px6:lib-in")
        except ValueError as error:
            assert "own bus" in str(error), error
        else:
            raise AssertionError("PX-6 output fed its own strip")
        patch.detach("second-listener")
        assert max(measure(labels[1])) < 150
    print("PX6_MAIN_MIX_TYPED_AUDIO_FANOUT_PASS", flush=True)

if __name__ == "__main__":
    main()
