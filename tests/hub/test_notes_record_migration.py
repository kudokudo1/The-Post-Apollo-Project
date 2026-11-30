#!/usr/bin/env python3
"""Actual file/SQLite rehearsal, interruption and restart on disposable data."""
import importlib.util
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import tempfile
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("migration",ROOT/"scripts/notes/record_migration_rehearsal.py")
m=importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
def encoded(doc):
    return (json.dumps(doc,ensure_ascii=False,indent=2)+"\n").encode("utf-8")
def refuse(fn,reason):
    try: fn()
    except m.Rejected as e: assert str(e)==reason,(str(e),reason)
    else: raise AssertionError("expected refusal "+reason)

for doc in fixtures:
    with tempfile.TemporaryDirectory() as d:
        root=Path(d)
        raw=encoded(doc)
        result=m.rehearsal(root,raw)
        assert result["status"]=="VERIFIED_CANDIDATE" and not result["liveWriteReady"]
        assert result["backupVerified"]
        assert (root/"source.json").read_bytes()==raw==(root/"backup.json").read_bytes()
        assert all(p.stat().st_mode&0o777==0o600 for p in root.iterdir())
        before={p.name:p.read_bytes() for p in root.iterdir()}
        assert m.inspect(root)==result
        assert before=={p.name:p.read_bytes() for p in root.iterdir()}
        refuse(lambda:m.rehearsal(root,raw),"EMPTY_ATTEMPT_DIRECTORY_REQUIRED")
        recovered=m.recover_copy(root,root/"recovered.json")
        assert recovered["status"]=="RECOVERY_COPY_VERIFIED"
        assert (root/"recovered.json").read_bytes()==raw
        try: m.recover_copy(root,root/"recovered.json")
        except FileExistsError: pass
        else: raise AssertionError("overwrite")
        assert m.inspect(root)==result

raw=encoded(fixtures[-1])
# Kill the actual child without running Python cleanup. Inspect after restart.
for phase in ("STARTED","BACKUP_VERIFIED","CANDIDATE_COMMITTED","VERIFIED"):
    with tempfile.TemporaryDirectory() as d:
        root=Path(d)
        pid=os.fork()
        if pid==0:
            try:
                m.rehearsal(root,raw,lambda p:os._exit(71) if p==phase else None)
            except BaseException:
                os._exit(72)
            os._exit(0)
        _,status=os.waitpid(pid,0)
        assert os.WIFEXITED(status) and os.WEXITSTATUS(status)==71
        result=m.inspect(root)
        assert result["status"]==("VERIFIED_CANDIDATE" if phase=="VERIFIED" else "RECOVERY_REVIEW")
        assert result["backupVerified"]==(phase!="STARTED")
        assert not result["liveWriteReady"]
        if phase!="STARTED":
            assert m.recover_copy(root,root/"recovered.json")["status"]=="RECOVERY_COPY_VERIFIED"
            assert (root/"recovered.json").read_bytes()==raw

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    m.rehearsal(root,raw)
    con=sqlite3.connect(root/"candidate.db")
    m.store.edit_note(con,"n1",4,"Changed","Other",105)
    con.close()
    result=m.inspect(root)
    assert result["status"]=="RECOVERY_REVIEW" and result["backupVerified"]
    assert not result["liveWriteReady"]
    assert m.recover_copy(root,root/"recovered.json")["status"]=="RECOVERY_COPY_VERIFIED"

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    m.rehearsal(root,raw)
    (root/"backup.json").write_bytes(b"bad")
    assert not m.inspect(root)["backupVerified"]
    refuse(lambda:m.recover_copy(root,root/"recovered.json"),"BACKUP_NOT_VERIFIED")
    assert not (root/"recovered.json").exists()

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    refuse(lambda:m.rehearsal(root,b'{"version":1,"version":2}'),"DUPLICATE_JSON_KEY")
    refuse(lambda:m.rehearsal(root,b'\xff'),"INVALID_SOURCE_UTF8")
    refuse(lambda:m.rehearsal(root,encoded({**fixtures[0],"extra":"preserve"})),"UNKNOWN_SOURCE_FIELDS")
    assert not list(root.iterdir())
    (root/"source.json").symlink_to("/dev/null")
    refuse(lambda:m.rehearsal(root,raw),"EMPTY_ATTEMPT_DIRECTORY_REQUIRED")
    assert m.inspect(root)["status"]=="RECOVERY_REVIEW"

with tempfile.TemporaryDirectory() as d:
    root=Path(d)
    m.rehearsal(root,raw)
    (root/"candidate.db").unlink()
    (root/"candidate.db").symlink_to("/dev/null")
    assert m.inspect(root)["status"]=="RECOVERY_REVIEW"
print("N3e exact-byte backups, v1-v4 readback, abrupt exit, tampering and exclusive recovery copy PASS")
