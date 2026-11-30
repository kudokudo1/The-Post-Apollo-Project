#!/usr/bin/env python3
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
ROOT=Path(__file__).resolve().parents[2]
path=ROOT/"scripts/notes/json_writer_authority.py"
spec=importlib.util.spec_from_file_location("gate",path)
gate=importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
def text(doc): return json.dumps(doc,ensure_ascii=False,indent=2)+"\n"
def refuse(fn,reason):
    try: fn()
    except gate.Rejected as e: assert str(e)==reason,(str(e),reason)
    else: raise AssertionError("expected refusal "+reason)

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    raw=text(fixtures[-1]).encode()
    (root/gate.SOURCE).write_bytes(raw)
    first=gate.load(root)
    assert first["source"].encode()==raw
    assert (root/gate.SOURCE).read_bytes()==raw
    assert (root/gate.OWNER).read_bytes()==gate.JSON_OWNER
    changed=json.loads(first["source"])
    changed["notes"][0]["body"]="changed"
    changed["notes"][0]["revision"]+=1
    changed["notes"][0]["updatedAtMs"]+=1
    result=gate.save(root,first["sourceHash"],text(changed))
    assert gate.load(root)["sourceHash"]==result["sourceHash"]
    refuse(lambda:gate.save(root,first["sourceHash"],text(fixtures[-1])),"SOURCE_CHANGED")
    assert (root/gate.SOURCE).read_text()==text(changed)
    # Actual separate process cannot get writer admission while lock is held.
    with gate.ownership(root):
        frame=json.dumps({"id":"1","op":"load","expected":None,"source":None})+"\n"
        p=subprocess.run([sys.executable,"-I","-B",str(path),d],input=frame,text=True,capture_output=True,timeout=10,check=True)
        assert json.loads(p.stdout)["error"]=="WRITER_BUSY"
    frozen=gate.freeze_json(root,result["sourceHash"])
    assert frozen.decode()==text(changed)
    refuse(lambda:gate.load(root),"JSON_AUTHORITY_LOCKED")
    refuse(lambda:gate.save(root,result["sourceHash"],text(changed)),"JSON_AUTHORITY_LOCKED")
    p=subprocess.run([sys.executable,"-I","-B",str(path),d],input=frame,text=True,capture_output=True,timeout=10,check=True)
    assert json.loads(p.stdout)["error"]=="JSON_AUTHORITY_LOCKED"
    assert (root/gate.SOURCE).read_bytes()==frozen
    (root/gate.OWNER).unlink()
    refuse(lambda:gate.load(root),"AUTHORITY_RECOVERY_REQUIRED")

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    assert gate.load(root)=={"source":None,"sourceHash":"ABSENT"}
    assert not (root/gate.SOURCE).exists()
    saved=gate.save(root,"ABSENT",text(fixtures[0]))
    assert (root/gate.SOURCE).stat().st_mode&0o777==0o600
    assert gate.load(root)["sourceHash"]==saved["sourceHash"]
    refuse(lambda:gate.save(root,"ABSENT",text(fixtures[0])),"SOURCE_CHANGED")
    (root/gate.SQLITE).touch()
    refuse(lambda:gate.load(root),"JSON_AUTHORITY_LOCKED")

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    (root/gate.SQLITE).touch()
    refuse(lambda:gate.load(root),"AUTHORITY_RECOVERY_REQUIRED")
    assert not (root/gate.OWNER).exists()
    assert not (root/gate.SOURCE).exists()

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    (root/gate.LOCK).symlink_to("/dev/null")
    try: gate.load(root)
    except OSError: pass
    else: raise AssertionError("symlink lock accepted")
    assert not (root/gate.OWNER).exists()

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    gate.load(root)
    (root/gate.OWNER).write_bytes(b"corrupt")
    refuse(lambda:gate.load(root),"JSON_AUTHORITY_LOCKED")
    assert not (root/gate.SOURCE).exists()

# Child dies holding the lock; kernel releases it, durable owner survives.
with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    gate.load(root)
    pid=os.fork()
    if pid==0:
        with gate.ownership(root): os._exit(73)
    _,status=os.waitpid(pid,0)
    assert os.WEXITSTATUS(status)==73
    assert gate.load(root)["sourceHash"]=="ABSENT"
print("N3g live JSON writer admission: flock, exact source CAS, durable freeze and restart PASS")
