"""Disposable metadata-only worker double, no audio, no device use."""
import json
import os
import sys
from pathlib import Path
assert os.environ.get("PA_PX7_MIC_PRIVATE") == "FIXTURE_ONLY"

def emit(**data):
    print(json.dumps(data), flush=True)

args=sys.argv[1:]
if "--list-takes" in args:
    emit(state="takes", takes=[], identities={})
elif "--mic-status" in args:
    emit(state="mic-status", request=args[args.index("--mic-status")+1], serial="23")
elif "--list" in args:
    emit(state="choices", devices=[{"name":"Synthetic receipt", "serial":"23"}], target=True, muted=True)
elif "--mic" in args:
    emit(state="live")
    assert sys.stdin.readline()=="stop\n", "feed must receive explicit graceful stop"
elif "--mic-memo" in args or "--mic-record" in args:
    emit(state="recording", micSerial="23")
    assert sys.stdin.readline()=="stop\n", "capture must receive explicit graceful stop"
    name="memo.wav" if "--mic-memo" in args else "record.wav"
    # No audio or files are created. Only fixture receipts exercise the UI.
    path=Path(args[args.index("--directory")+1]) / name
    emit(state="saved", take=path.as_uri(), seconds=1)
