"""Indicative private CPU accounting: direct loopbacks vs shared insert rack."""
from contextlib import ExitStack
import array
import math
import os
from pathlib import Path
import time
import test_socket_defined_audio_patch as f
from px6_speaker_mix import PREFIX,STRIPS,SpeakerMix
from px6_speaker_session import SpeakerOutput
from media_deck_patch import props

def main():
    f.assert_private_graph();runtime=Path(os.environ["XDG_RUNTIME_DIR"])
    class Session:
        fixture=True;prefix=PREFIX;directory=runtime
        graph=staticmethod(f.graph);command=staticmethod(f.command)
    f.command("pw-cli","create-node","adapter","{ factory.name=support.null-audio-sink node.name=rack-budget-physical media.class=Audio/Sink object.linger=true audio.position=[ FL FR ] }")
    physical=f.eventually_endpoint("rack-budget-physical")
    raw=runtime/"budget-diagnostic.raw";pcm=array.array("h")
    for i in range(48000):
        pcm.extend((round(500*math.sin(2*math.pi*220*i/48000)),round(500*math.sin(2*math.pi*330*i/48000))))
    with raw.open("wb") as fd:
        for _ in range(12):pcm.tofile(fd)
    def ticks(pid):
        # This process is inside a disposable PID namespace; no user
        # process records or real sound devices are accessible.
        fields=Path(f"/proc/{pid}/stat").read_text().rsplit(")",1)[1].split()
        return int(fields[11])+int(fields[12])
    daemon=[int(p.name) for p in Path("/proc").iterdir() if p.name.isdigit() and (p/"comm").exists()
            and (p/"comm").read_text().strip() in ("pipewire","wireplumber")]
    def measure(pids,seconds=2):
        before=sum(ticks(i) for i in pids);start=time.monotonic();time.sleep(seconds)
        return 100*(sum(ticks(i) for i in pids)-before)/os.sysconf("SC_CLK_TCK")/(time.monotonic()-start)
    def wire(src,dst):
        ids=f.wait_for(lambda:p if all(k in (p:=f.key_to_ports()) for k in (src,dst)) else None)
        f.command("pw-link",str(ids[src]),str(ids[dst]))
    for processing in (False,True):
        with ExitStack() as stack,SpeakerMix(session=Session(),insert_targets=STRIPS+("main",) if processing else ()) as mix,SpeakerOutput(mix,physical.serial) as out:
            workers=sorted({p.pid for p in mix.processes.values()}|{out.process.pid})
            pids=sorted(set(workers+daemon))
            idle=measure(pids)
            for strip in STRIPS:
                label="budget-"+strip
                f.start(stack,f.cat_args("-p",label),stdin=stack.enter_context(raw.open("rb")))
                for ch in ("FL","FR"):wire((label,"output_"+ch),(mix.input_name(strip),"playback_"+ch))
            time.sleep(.4);active=measure(pids)
            assert out.ready() and all(mix._wired(f.graph(),s) for s in STRIPS)
            print("PX6_INSERT_RESOURCE", "rack" if processing else "legacy",
                  "workers",len(workers),"idle_one_core_pct",round(idle,2),"all_active_one_core_pct",round(active,2),flush=True)
        f.wait_for(lambda:not any(str(props(x).get("node.name","")).startswith(PREFIX) for x in f.graph()))
if __name__=="__main__":main()
