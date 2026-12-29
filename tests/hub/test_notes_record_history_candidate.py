#!/usr/bin/env python3
"""Real SQLite, disposable fixture only; no runtime path or authority changes."""
import json
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/"scripts/notes"))
import record_history_candidate as history
import record_storage_candidate as records

legacy=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))[-1]

def refuse(fn,reason):
    try:
        fn()
    except records.Rejected as exc:
        assert str(exc)==reason,(str(exc),reason)
    else:
        raise AssertionError("expected "+reason)

def ref(slot,note,pin=None):
    return {"slotId":slot,"noteId":note,"pinnedRevision":pin}

def counts(con):
    return tuple(con.execute("SELECT count(*) FROM history_candidate_"+k).fetchone()[0]
                 for k in ("bodies","versions","checkpoints","checkpoint_refs"))

with tempfile.TemporaryDirectory(prefix="notes-history-fixture-") as d:
    path=Path(d)/"history.db"
    con=sqlite3.connect(path)
    refuse(lambda:history.initialize(con),"UNSUPPORTED_SCHEMA")
    assert not con.execute("SELECT name FROM sqlite_master").fetchall()
    records.rehearse_import(con,legacy)
    original=records.reconstruct(con)
    refuse(lambda:history.capture_note_version(con,"n1",4),"HISTORY_NOT_INITIALIZED")
    assert history.initialize(con)=={"historyCandidateVersion":1,"writeReady":False}
    refuse(lambda:history.initialize(con),"HISTORY_ALREADY_INITIALIZED")
    assert records.reconstruct(con)==original
    assert con.execute("PRAGMA user_version").fetchone()[0]==records.SCHEMA
    refuse(lambda:history.capture_note_version(con,"n1",3),"STALE_REVISION")
    refuse(lambda:history.capture_note_version(con,"n1",True),"INVALID_REVISION")
    refuse(lambda:history.read_note_version(con,"n1",3),"VERSION_NOT_CAPTURED")
    before=history.capture_note_version(con,"n1",4)
    assert before["note"]==original["notes"][0]
    assert before["snapshotSha256"]==records.digest(before["note"])
    assert history.capture_note_version(con,"n1",4)==before
    assert counts(con)==(1,1,0,0)

    # Existing document owner changes metadata without changing body.
    records.set_metadata(con,"n1",4,["forest","work"],True,105)
    newer=history.capture_note_version(con,"n1",5)
    assert newer["bodySha256"]==before["bodySha256"]
    assert newer["snapshotSha256"]!=before["snapshotSha256"]
    assert counts(con)==(1,2,0,0)
    assert history.note_history(con,"n1",0,1)["nextAfter"]==4
    assert history.note_history(con,"n1",4,1)["items"][0]["revision"]==5

    c=history.create_composition(con,"Research")
    assert c=={"id":"c1","revision":1,"title":"Research"}
    refs=[ref("r1","n1"),ref("r2","n1",4),ref("r3","n2")]
    refuse(lambda:history.replace_references(con,"c1",1,[ref("r1","n99")]),"UNKNOWN_LINK_TARGET")
    refuse(lambda:history.replace_references(con,"c1",1,[ref("r1","n1",3)]),"VERSION_NOT_CAPTURED")
    refuse(lambda:history.replace_references(con,"c1",1,[ref("r1","n1"),ref("r1","n2")]),"INVALID_REFERENCE")
    assert history.replace_references(con,"c1",1,refs)["revision"]==2
    refuse(lambda:history.replace_references(con,"c1",1,[]),"STALE_COMPOSITION_REVISION")
    refuse(lambda:history.replace_references(con,"c1",2,refs),"NO_CHANGE")
    assert history.backlinks(con,"n1")["items"][0]["references"]==refs[:2]

    # Metadata-only history, composition navigation and backlinks refuse all
    # reads from both original and historical bodies.
    def audit(action,table,column,database,trigger):
        if action==sqlite3.SQLITE_READ and table in ("bodies","history_candidate_bodies"):
            return sqlite3.SQLITE_DENY
        return sqlite3.SQLITE_OK
    con.set_authorizer(audit)
    view=history.resolve_composition(con,"c1")
    assert [r["resolvedRevision"] for r in view["references"]]==[5,4,1]
    assert history.note_history(con,"n1")["items"][0]["revision"]==4
    assert history.backlinks(con,"n2")["items"][0]["references"]==refs[2:]
    con.set_authorizer(None)
    assert counts(con)==(1,2,0,0)
    refuse(lambda:history.capture_composition(con,"c1",2,{"r1":4,"r2":4,"r3":1}),"STALE_SOURCE_REVISIONS")
    refuse(lambda:history.capture_composition(con,"c1",2,{"r1":5,"r2":4}),"STALE_SOURCE_REVISIONS")
    assert counts(con)==(1,2,0,0)

    # A failure after capturing previously uncaptured n2 leaves no new
    # payload/version, checkpoint, or sequence counter committed.
    con.execute("""CREATE TEMP TRIGGER fail_manifest BEFORE INSERT ON history_candidate_checkpoints
        BEGIN SELECT RAISE(ABORT,'injected'); END""")
    try:
        history.capture_composition(con,"c1",2,{"r1":5,"r2":4,"r3":1})
    except sqlite3.IntegrityError:
        pass
    else:
        raise AssertionError("expected injected failure")
    assert counts(con)==(1,2,0,0)
    assert con.execute("SELECT next_checkpoint FROM history_candidate_meta").fetchone()[0]==1
    con.execute("DROP TRIGGER fail_manifest")
    cp1=history.capture_composition(con,"c1",2,{"r1":5,"r2":4,"r3":1})
    assert cp1["checkpointId"]==1
    assert cp1["manifestSha256"]==records.digest(cp1["manifest"])
    assert history.capture_composition(con,"c1",2,{"r1":5,"r2":4,"r3":1})==cp1
    assert counts(con)==(2,3,1,3)

    # Same composition revision, later source revision -> distinct checkpoint.
    records.edit_note(con,"n1",5,"Renamed","New body 🌲",106)
    assert history.resolve_composition(con,"c1")["references"][0]["resolvedRevision"]==6
    cp2=history.capture_composition(con,"c1",2,{"r1":6,"r2":4,"r3":1})
    assert cp2["checkpointId"]==2
    assert cp2["manifest"]["revision"]==cp1["manifest"]["revision"]
    assert cp2["manifestSha256"]!=cp1["manifestSha256"]
    assert history.read_composition_checkpoint(con,1)==cp1

    # Existing note owner still controls unlink/delete; the composite
    # separately preserves a missing live reference and pinned history.
    records.set_links(con,"n1",6,[],107)
    records.delete_note(con,"n1",7,True)
    replacement=records.create_note(con,"Replacement","New",108)
    assert replacement["id"]=="n3"
    view=history.resolve_composition(con,"c1")
    assert [r["state"] for r in view["references"]]==["MISSING","AVAILABLE","AVAILABLE"]
    assert view["references"][0]["resolvedRevision"] is None
    assert history.read_note_version(con,"n1",4)==before
    refuse(lambda:history.capture_composition(con,"c1",2,{"r1":7,"r2":4,"r3":1}),"MISSING_SOURCE")
    refuse(lambda:history.replace_references(con,"c1",2,refs+[ref("r4","n1")]),"UNKNOWN_LINK_TARGET")
    assert history.replace_references(con,"c1",2,[refs[2],refs[1],refs[0]])["revision"]==3
    assert history.read_composition_checkpoint(con,2)==cp2

    # Append-only records resist mutation, and reopen remains exact.
    try:
        con.execute("UPDATE history_candidate_versions SET title='changed' WHERE note_id='n1'")
    except sqlite3.IntegrityError:
        con.rollback()
    else:
        raise AssertionError("immutable trigger did not fire")
    assert con.execute("PRAGMA foreign_key_check").fetchall()==[]
    assert con.execute("PRAGMA integrity_check").fetchone()[0]=="ok"
    con.close()
    con=sqlite3.connect(path)
    assert history.read_composition_checkpoint(con,1)==cp1
    assert history.read_composition_checkpoint(con,2)==cp2
    assert history.read_note_version(con,"n1",4)==before
    assert history.resolve_composition(con,"c1")["revision"]==3
    # Deliberate corruption in disposable fixture, bypassing trigger to test
    # independent digest verification (not a hostile-database defense).
    con.execute("DROP TRIGGER history_candidate_immutable_bodies_update")
    con.execute("UPDATE history_candidate_bodies SET body='corrupt' WHERE body_hash=?",(before["bodySha256"],))
    con.commit()
    refuse(lambda:history.read_note_version(con,"n1",4),"CHECKPOINT_INTEGRITY_FAILED")
    refuse(lambda:history.read_composition_checkpoint(con,1),"CHECKPOINT_INTEGRITY_FAILED")
    con.close()
print("Notes N3 history candidate: exact identity/revisions, body dedup, metadata-only navigation, pinned/live refs, backlinks, stale and missing refusal, rollback, immutable checkpoints and fresh-connection recovery PASS")
