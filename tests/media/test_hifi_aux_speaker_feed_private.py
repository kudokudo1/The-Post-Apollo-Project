"""Hardware-free witness for real dedicated Library MPD -> private speaker feed."""
from contextlib import ExitStack
import json
import os
from pathlib import Path
import sys
import wave

import test_socket_defined_audio_patch as f
from test_optical_io_native import AUDIO, MEDIA, OWNER_START
from hifi_owner_identity import birth_ticks
from media_controller_cli import send
from px6_patch_input import connect, plan
from px6_speaker_mix import PREFIX, STRIPS, SpeakerMix
from px6_speaker_session import SpeakerOutput

# Only the private graph admission changes. Start the actual flagged owner.
START = OWNER_START[:OWNER_START.index('if sys.argv[2] == "optical":')] + """
owner.run(Path(sys.argv[1]), sys.argv[2], int(sys.argv[3]), use_speaker_aux=True)
"""


def main():
    f.assert_private_graph()
    root = Path(os.environ["XDG_RUNTIME_DIR"])
    def sink(name):
        f.command("pw-cli","create-node","adapter",
                  "{ factory.name=support.null-audio-sink "
                  f"node.name={name} media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }}")
        return f.eventually_endpoint(name)
    def wire(a,b):
        for ch in ("FL","FR"):
            keys=[(a[0],a[1]+ch),(b[0],b[1]+ch)]
            mapping=f.wait_for(lambda: m if all(k in (m:=f.key_to_ports()) for k in keys) else None)
            f.command("pw-link",str(mapping[keys[0]]),str(mapping[keys[1]]))

    chosen=sink("fixture-explicit-hi-fi-speaker")
    unrelated=sink("fixture-unrelated-speaker")
    px6_target=sink("fixture-px6-aux-speaker")
    class Session:
        fixture = True
        prefix = PREFIX
        directory = root
        graph = staticmethod(f.graph)
        command = staticmethod(f.command)
    raw=root/"prepared.raw"
    pair=(440,660)
    f.make_tone(raw,*pair)
    music=root/"music";music.mkdir()
    with wave.open(str(music/"prepared.wav"),"wb") as wav:
        wav.setparams((2,2,48000,0,"NONE","not compressed"))
        wav.writeframes(raw.read_bytes())

    with ExitStack() as stack, SpeakerMix(session=Session(),insert_targets=STRIPS+("main",) if os.environ.get("PA_TEST_INSERT_ALL")=="1" else ()) as mix, SpeakerOutput(mix, px6_target.serial) as px6:
        mix._publish(output=str(px6_target.serial))
        def monitor(endpoint,label):
            path=root/(label+".pcm")
            f.start(stack,f.cat_args("-r",label),stdout=stack.enter_context(path.open("wb")))
            wire((endpoint.name,"monitor_"),(label,"input_"))
            return path
        received=monitor(chosen,"aux-speaker-witness")
        other=monitor(unrelated,"aux-unrelated-witness")
        routed=monitor(px6_target,"aux-px6-witness")
        def measured(path):
            offset=path.stat().st_size
            f.wait_for(lambda:path.stat().st_size>offset+64000)
            with path.open("rb") as pcm:
                pcm.seek(-19200,2)
                return f.measure(pcm.read(),pair)
        owner_log=root/"hifi-aux-owner.log"
        owner=f.start(stack,["/usr/bin/env",f"PYTHONPATH={MEDIA}:{AUDIO}",sys.executable,
                             "-B","-c",START,str(music),chosen.name,str(chosen.serial)],
                      stdout=stack.enter_context(owner_log.open("wb")))
        path=root/"post-apollo-media"/"owned-hifi.sock"
        export=root/"post-apollo-media"/"owned-hifi.aux-audio.json"
        f.wait_for(lambda:path.is_socket() or owner.poll() is not None)
        assert owner.poll() is None, owner_log.read_text()
        peer=f"{owner.pid}:{birth_ticks(owner.pid)}"
        def ask(op,args=None):
            result=send(path,op,args,owner_peer=peer)
            assert result["ok"], (result,owner_log.read_text())
            return result["result"]

        ref={"source":"local-mpd","kind":"track","id":"prepared.wav"}
        def loaded():
            reply=send(path,"load",{"ref":ref},owner_peer=peer)
            if reply["ok"]:
                return True
            assert "lsinfo" in reply["error"]["reason"], (reply,owner_log.read_text())
            return False
        f.wait_for(loaded)
        assert max(measured(received))<250
        assert not export.exists()
        ask("play")
        f.wait_for(export.exists)
        witness=json.loads(export.read_text())["audioOutputs"]["hifi:speaker-aux"]
        assert witness["name"]=="post-apollo-hifi-library-speaker-source"
        assert witness["serial"] not in (str(chosen.serial),str(unrelated.serial))
        scores=measured(received)
        assert min(scores)>1500 and max(measured(other))<250, scores
        owned=[n for n in f.graph() if n["type"]=="PipeWire:Interface:Link"
               and n["info"]["props"].get("post-apollo.hifi-aux-speaker.link")]
        assert len(owned)==2
        assert max(measured(routed))<250
        (root / "mix.json").unlink()  # private fixture only; no consumer is running
        mix._publish(output=str(chosen.serial))
        f.refuses(lambda: plan(f.graph(), "hifi:speaker-aux", witness["epoch"]))
        (root / "mix.json").unlink()
        mix._publish(output=str(px6_target.serial))
        with connect(f.graph,"hifi:speaker-aux",witness["epoch"]) as valid:
            assert valid() and px6.ready()
            assert min(measured(routed))>1500 and min(measured(received))>1500
            mix.set_strip("patch",muted=True)
            assert max(measured(routed))<250 and min(measured(received))>1500
            mix.set_strip("patch",muted=False)
        assert max(measured(routed))<250 and min(measured(received))>1500
        with connect(f.graph,"hifi:speaker-aux",witness["epoch"],mode="mono") as valid:
            assert valid() and px6.ready()
            offset=routed.stat().st_size
            f.wait_for(lambda:routed.stat().st_size>offset+64000)
            with routed.open("rb") as pcm:
                pcm.seek(-19200,2)
                mono=pcm.read()
            assert min(f.measure(mono,(pair[0],pair[0])))>1500
            assert max(f.measure(mono,(pair[1],pair[1])))<250
            assert min(measured(received))>1500
        assert json.loads(export.read_text())["audioOutputs"]["hifi:speaker-aux"]["epoch"]==witness["epoch"]
        from px6_patch_split import SplitMatrix
        with SplitMatrix(f.graph,"hifi:speaker-aux",witness["epoch"]) as matrix:
            assert matrix.validate() and px6.ready()
            assert min(measured(received))>1500
            matrix.set_balance(-1)
            offset=routed.stat().st_size
            f.wait_for(lambda:routed.stat().st_size>offset+64000)
            with routed.open("rb") as pcm:
                pcm.seek(-19200,2);split=pcm.read()
            assert min(f.measure(split,(pair[0],pair[0])))>1500
            assert max(f.measure(split,(pair[1],pair[1])))<250
            assert min(measured(received))>1500 and export.exists()
            assert json.loads(export.read_text())["audioOutputs"]["hifi:speaker-aux"]["epoch"]==witness["epoch"]
        assert max(measured(routed))<250 and min(measured(received))>1500
        # Add a deliberately foreign link in the disposable graph. Guard must
        # withdraw its own output, not delete the foreign source or stop MPD.
        f.start(stack,f.cat_args("-p","unowned-tone"),stdin=stack.enter_context(raw.open("rb")))
        wire(("unowned-tone","output_"),(witness["name"],"playback_"))
        f.wait_for(lambda:not export.exists())
        assert max(measured(received))<250
        assert ask("snapshot")["session"]["state"]=="play"
        assert f.eventually_endpoint(chosen.name).serial==chosen.serial
        print("HIFI_AUX_OWNED_SPEAKER_PASS",tuple(round(v) for v in scores),
              "distinct PX-6 path/mute/unplug verified; foreign ingress revoked export")


if __name__=="__main__":
    main()
