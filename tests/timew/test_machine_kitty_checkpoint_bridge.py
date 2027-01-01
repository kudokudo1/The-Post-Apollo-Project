#!/usr/bin/env python3
"""Isolated opaque mark/selection receipt and explicit full-save boundary."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "services/time"))
from MachineKittyCheckpointBridge import invoke, attach_mark, OWNER
from MachineRestoreCheckpoint import restore_checkpoint, RestoreError

ID = "00000000-0000-4000-8000-000000000001"

with tempfile.TemporaryDirectory() as temp:
    home = Path(temp)
    runtime = home / "runtime"
    runtime.mkdir(mode=0o700)
    helper = home / ".local/bin/pretty-kitty-checkpoint"
    helper.parent.mkdir(parents=True)
    helper.write_text("fictional")
    helper.chmod(0o700)
    calls = []
    def run(args, **opts):
        calls.append(args)
        assert opts["shell"] is False and opts["timeout"] == 16
        assert len(args) == 4 and args[2:] == ["--mark", ID]
        prefix = "KITTY CHECKPOINT MARKED" if args[1] == "save" else "KITTY MARK SELECTED"
        return subprocess.CompletedProcess(args, 0, (prefix+" // "+ID+"\n").encode())
    with patch.dict(os.environ, {"XDG_RUNTIME_DIR":str(runtime)}), patch.object(Path, "home", return_value=home):
        assert invoke("save", ID, runner=run)["status"] == "not_managed"
        (runtime / OWNER).mkdir(mode=0o700)
        # Explicit injection models the already native-qualified private socket owner.
        assert invoke("save", ID, runner=run, private_check=lambda *_:True)["status"] == "saved"
        assert invoke("select", ID, runner=run)["status"] == "selected_next_launch"
        assert invoke("save", ID, runner=run, private_check=lambda *_:False)["status"] == "failed"
        assert invoke("select", "wrong", runner=run)["status"] == "failed"
        assert len(calls) == 2
        assert invoke("select", ID, runner=lambda *a,**k:subprocess.CompletedProcess([],0,b"WRONG PRIVATE TEXT"))["status"] == "failed"
        assert invoke("select", ID, runner=lambda *a,**k:subprocess.CompletedProcess([],10,b""))["status"] == "not_available"
        helper.chmod(0o777)
        assert invoke("select", ID, runner=run)["status"] == "failed"

request = {"label":"test","review":None,"selection":None}
saved = {"status":"saved","checkpoint":{"id":ID},"verification":{"status":"readback_verified"}}
actions=[]
def mark(i):
    actions.append(i)
    return {"checkpoint_id":i,"status":"failed"}
assert attach_mark(request,saved,adapter=mark)["status"] == "saved"
assert actions == [ID]
assert attach_mark(dict(request,review={"namespace":"x"},selection={}),saved,adapter=mark) == saved
assert attach_mark(request,dict(saved,status="saved_unverified"),adapter=mark)["status"] == "saved_unverified"
assert actions == [ID]

class Journal:
    def __init__(self, pending): self._pending=pending
    def pending(self): return self._pending
def store(i):
    return {"status":"loaded","checkpoint":{"id":ID},"document":{"windows":[]}}
selected=[]
def select(i):
    selected.append(i)
    return {"checkpoint_id":i,"status":"selected_next_launch"}
try:
    restore_checkpoint("wrong",load_adapter=store,kitty_select_adapter=select)
    raise AssertionError("foreign checkpoint admitted")
except RestoreError: pass
assert not selected
assert restore_checkpoint(ID,load_adapter=store,journal_factory=lambda _:Journal(True),kitty_select_adapter=select)["status"] == "needs_attention"
assert not selected
result=restore_checkpoint(ID,load_adapter=store,journal_factory=lambda _:Journal(False),kitty_select_adapter=select)
assert result["kitty_checkpoint"] == {"checkpoint_id":ID,"status":"selected_next_launch"}
assert selected == [ID] and result["status"] == "complete"
print("MACHINE KITTY // EXACT OPAQUE MARK, CUSTOM REFUSAL, RECEIPT, JOURNAL AND NEXT LAUNCH PASS")
