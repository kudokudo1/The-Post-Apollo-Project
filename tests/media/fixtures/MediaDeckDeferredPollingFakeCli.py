"""Recording stand-in used only by the mounted Deck fixture; no socket/audio."""
import fcntl
import json
import os
from pathlib import Path
import sys
import time

root = Path(os.environ["PA_DECK_PENDING_DATA"])
lock = (root / "lock").open("w")
# The Deck may poll another bridge concurrently. Serialize the fixture
# journal instead of letting incidental polling fail a tested command.
fcntl.flock(lock, fcntl.LOCK_EX)
journal = root / "calls.jsonl"
args = sys.argv[1:]
actions = ("snapshot", "select", "load", "play")
op = next((item for item in args if item in actions), None)
if op is None:
    # A gain read isn't part of the fixture and cannot produce a recording.
    sys.exit(2)
prior = [json.loads(line) for line in journal.read_text().splitlines()] if journal.exists() else []
epoch = "f" * 32
stage = "c" * 32
playlist = [{"ref": {"source": "radio-browser", "kind": "station", "id": "station-" + letter},
             "title": "Test station " + letter, "live": True} for letter in "AB"]
ref = playlist[0]["ref"]
load_ref = playlist[1]["ref"]
gen = 7 + sum(x[0] != "snapshot" for x in prior)
selected = any(x[0] == "select" for x in prior)
has_stage = any(x[0] == "load" for x in prior)
played = any(x[0] == "play" for x in prior)
loaded = ({"ref":load_ref, "item":playlist[1], "queueId":"31"} if played else
          {"ref":load_ref, "item":playlist[1], "queueId":None, "stageId":stage} if has_stage else None)
session = {"state":"play" if played else "stop", "observed":True, "ownedByController":played}
with journal.open("a") as stream:
    stream.write(json.dumps([op, args]) + "\n")
if op == "snapshot":
    time.sleep(.16)
    result = {"ownerEpoch":epoch, "generation":gen, "session":session, "loaded":loaded,
              "browse":{"source":"radio-browser","items":playlist}, "selection":ref if selected else None}
else:
    assert args[args.index("--owned-hifi-peer") + 1] == "1234:999"
    assert args[args.index("--expect-owner-epoch") + 1] == epoch
    assert int(args[args.index("--expect-generation") + 1]) == gen
    assert "--autoplay" not in args
    if op == "select":
        assert args[args.index("select") + 1] == ref["id"]
        result = {"selection":ref}
    elif op == "load":
        assert args[args.index("--uri") + 1] == load_ref["id"]
        loaded = {"ref":load_ref,"item":playlist[1],"queueId":None,"stageId":stage}
        result = {"loaded":loaded, "session":session, "commandIssued":True}
    else:
        assert has_stage and not played and args[args.index("--expect-stage-id")+1] == stage
        assert "--expect-media-id=station-B" in args and "--expect-queue-id" not in args
        result = {"session":session,"commandIssued":True}
    gen += 1
print(json.dumps({"version":1,"ownerEpoch":epoch,"generation":gen,"ok":True,"result":result}))
