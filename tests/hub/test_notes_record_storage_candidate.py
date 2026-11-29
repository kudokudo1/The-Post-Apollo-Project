#!/usr/bin/env python3
"""Disposable real SQLite tests using fixtures from actual live JS policy."""
import copy
import importlib.util
import json
from pathlib import Path
import sqlite3
import subprocess
import tempfile
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location("candidate",ROOT/"scripts/notes/record_storage_candidate.py")
store=importlib.util.module_from_spec(spec)
spec.loader.exec_module(store)
fixtures=json.loads(subprocess.check_output(["node",str(ROOT/"tests/hub/notes_record_storage_oracle.cjs")]))
def refuse(fn, reason):
    try:
        fn()
    except store.Rejected as exc:
        assert str(exc)==reason,(str(exc),reason)
    else:
        raise AssertionError("expected refusal "+reason)

for legacy in fixtures:
    con=sqlite3.connect(":memory:")
    original=copy.deepcopy(legacy)
    result=store.rehearse_import(con,legacy)
    assert result["writeReady"] is False
    assert legacy==original
    assert store.reconstruct(con)==store.canonical(legacy)
    refuse(lambda:store.rehearse_import(con,legacy),"EMPTY_CANDIDATE_REQUIRED")
    con.close()

bad=copy.deepcopy(fixtures[-1])
bad["notes"][0]["links"]=["n99"]
con=sqlite3.connect(":memory:")
refuse(lambda:store.rehearse_import(con,bad),"UNKNOWN_LINK_TARGET")
assert not con.execute("SELECT name FROM sqlite_master").fetchall()
con.close()

with tempfile.TemporaryDirectory() as d:
    path=Path(d)/"disposable.db"
    con=sqlite3.connect(path)
    store.rehearse_import(con,fixtures[-1])
    original=store.reconstruct(con)
    # Actual SQLite authorizer proves catalog does not read the bodies table.
    reads=[]
    def audit(action,a,b,c,e):
        if action==sqlite3.SQLITE_READ:
            reads.append((a,b))
            if a=="bodies": return sqlite3.SQLITE_DENY
        return sqlite3.SQLITE_OK
    con.set_authorizer(audit)
    page=store.catalog(con,0,1)
    assert page["items"][0]["id"]=="n1" and page["nextAfter"]==1
    assert store.catalog(con,1,1)["items"][0]["id"]=="n2"
    assert all(a!="bodies" for a,b in reads)
    con.set_authorizer(None)
    assert store.read_body(con,"n1")["body"]==original["notes"][0]["body"]
    # Guard the other note, all tag/link records, and the folder against rewrites.
    for table,condition in (("notes","OLD.id='n2'"),("bodies","OLD.id='n2'"),("tags","1"),("links","1"),("folders","1")):
        for op in ("UPDATE","DELETE"):
            con.execute(f"CREATE TEMP TRIGGER guard_{table}_{op} BEFORE {op} ON {table} WHEN {condition} BEGIN SELECT RAISE(ABORT,'unexpected rewrite'); END")
    assert store.edit_note(con,"n1",4,"Renamed","Long "+"🌲"*40000,105)["revision"]==5
    refuse(lambda:store.edit_note(con,"n1",4,"Stale","bad",106),"STALE_REVISION")
    # Force failure after metadata update but before body update.
    con.execute("CREATE TEMP TRIGGER fail_body BEFORE UPDATE ON bodies WHEN OLD.id='n1' BEGIN SELECT RAISE(ABORT,'injected'); END")
    try:
        store.edit_note(con,"n1",5,"Failed","different",106)
    except sqlite3.IntegrityError:
        pass
    else:
        raise AssertionError("expected rollback")
    assert store.read_body(con,"n1")["revision"]==5
    assert store.catalog(con)["items"][0]["title"]=="Renamed"
    con.close()
    con=sqlite3.connect(path)
    final=store.reconstruct(con)
    assert final["notes"][0]["links"]==["n2"]
    assert final["notes"][0]["tags"]==["forest"]
    assert final["notes"][0]["favorite"] is True
    assert final["notes"][0]["folderId"]=="f1"
    assert final["notes"][1]==original["notes"][1]
    assert final["folders"]==original["folders"]
    assert store.read_body(con,"n1")["body"]=="Long "+"🌲"*40000
    for i in range(1000):
        store.create_note(con,"Synthetic "+str(i),"x"*1200,200+i)
    cursor=0; ids=[]
    while cursor is not None:
        page=store.catalog(con,cursor,100)
        ids.extend(n["id"] for n in page["items"])
        cursor=page["nextAfter"]
    assert len(ids)==len(set(ids))==1002
    assert store.read_body(con,"n1002")["body"]=="x"*1200
    refuse(lambda:store.create_note(con,"Too long","x"*(store.MAX_BODY+1),2000),"INVALID_NOTE")
    assert con.execute("PRAGMA integrity_check").fetchone()[0]=="ok"
    con.close()
print("Notes N3a: real SQLite v1-v4 parity, metadata-only paging, row isolation, rollback, reopen, 1002 notes PASS")


# N3b: metadata/relationships and folder operations preserve body and identity.
con=sqlite3.connect(":memory:")
store.rehearse_import(con,fixtures[-1])
initial=store.reconstruct(con)
assert store.folder_catalog(con)[0]["total"]==1
assert store.relationship_catalog(con,"n2")["items"]==[
    {"id":"n1","title":"Original","folderId":"f1","outgoing":False,"incoming":True}]
assert store.create_folder(con,"f1","Nested")=={"id":"f2","revision":1}
refuse(lambda:store.create_folder(con,"f1","nested"),"DUPLICATE_FOLDER")
refuse(lambda:store.create_folder(con,"f99","Missing"),"UNKNOWN_FOLDER")
assert store.rename_folder(con,"f2",1,"Renamed")["revision"]==2
refuse(lambda:store.rename_folder(con,"f2",1,"Stale"),"STALE_REVISION")
assert store.move_note(con,"n1",4,"f2",105)["revision"]==5
assert store.folder_catalog(con)[0]["total"]==1
assert store.folder_catalog(con)[1]["total"]==1
refuse(lambda:store.delete_folder(con,"f2",2,True),"FOLDER_NOT_EMPTY")
refuse(lambda:store.delete_folder(con,"f1",1,True),"FOLDER_NOT_EMPTY")
assert store.set_metadata(con,"n1",5,["forest","work"],False,106)["revision"]==6
refuse(lambda:store.set_metadata(con,"n1",6,["work","work"],True,107),"INVALID_NOTE_METADATA")
refuse(lambda:store.set_links(con,"n1",6,["n99"],107),"UNKNOWN_LINK_TARGET")
assert store.set_links(con,"n2",1,["n1"],107)["revision"]==2
assert store.relationship_catalog(con,"n1")["items"][0]["incoming"] is True
refuse(lambda:store.delete_note(con,"n1",6,True),"UNLINK_NOTE_FIRST")
refuse(lambda:store.delete_note(con,"n1",6,False),"CONFIRM_REQUIRED")
assert store.note_detail(con,"n1")["body"]==initial["notes"][0]["body"]
# Inject failure after removing old tags, before publishing replacement.
con.execute("CREATE TEMP TRIGGER fail_tag BEFORE INSERT ON tags WHEN NEW.tag='fail' BEGIN SELECT RAISE(ABORT,'injected'); END")
try:
    store.set_metadata(con,"n1",6,["fail"],True,108)
except sqlite3.IntegrityError:
    pass
else:
    raise AssertionError("expected atomic rollback")
assert store.note_detail(con,"n1")["tags"]==["forest","work"]
assert store.note_detail(con,"n1")["revision"]==6
assert store.set_links(con,"n1",6,[],109)["revision"]==7
assert store.set_links(con,"n2",2,[],110)["revision"]==3
assert store.delete_note(con,"n1",7,True)["deleted"]
assert store.note_detail(con,"n1") is None
assert store.delete_folder(con,"f2",2,True)["deleted"]
assert store.create_folder(con,"f1","Replacement")["id"]=="f3"
assert store.create_note(con,"New","Markdown",111,"f3")["id"]=="n3"
assert store.note_detail(con,"n3")["folderId"]=="f3"
assert store.note_detail(con,"n2")["body"]==initial["notes"][1]["body"]
assert not con.execute("PRAGMA foreign_key_check").fetchall()
p="f3"
for depth in range(3,9):
    p=store.create_folder(con,p,"Depth "+str(depth))["id"]
refuse(lambda:store.create_folder(con,p,"Too deep"),"FOLDER_DEPTH_LIMIT")
con.close()
print("Notes N3b: explicit folder CRUD, moves, metadata, directed links, guarded deletes and rollback PASS")

# Explicit root-depth boundary, independent of the earlier fixture.
con=sqlite3.connect(":memory:")
store.rehearse_import(con,{"version":1,"nextId":1,"notes":[]})
parent=None
for i in range(8):
    parent=store.create_folder(con,parent,"Level "+str(i+1))["id"]
refuse(lambda:store.create_folder(con,parent,"Ninth"),"FOLDER_DEPTH_LIMIT")
assert len(store.folder_catalog(con))==8
con.close()


# N3c search: actual contentless FTS5, literal query semantics and atomic updates.
con=sqlite3.connect(":memory:")
store.rehearse_import(con,fixtures[-1])
def found(query,**kw):
    cursor=0
    ids=[]
    while cursor is not None:
        page=store.search(con,query,after=cursor,**kw)
        assert all("body" not in row for row in page["items"])
        ids.extend(row["id"] for row in page["items"])
        next_cursor=page["nextAfter"]
        assert next_cursor is None or next_cursor>cursor
        cursor=next_cursor
    return ids
assert found("MARKDOWN")==["n1"]
assert found("#FOREST")==["n1"]
assert found("for")==["n1"]
assert found("other",favorites=True)==[]
assert found("🌲")==["n1"]
assert found("**")==["n1"]
assert found("absent")==[]
# Ordinary long queries and tag filters must not read the bodies table.
def no_body(action,a,b,c,e):
    if action==sqlite3.SQLITE_READ and a=="bodies":
        return sqlite3.SQLITE_DENY
    return sqlite3.SQLITE_OK
con.set_authorizer(no_body)
assert found("markdown")==["n1"]
assert found("#forest")==["n1"]
assert found("",limit=1)==["n1","n2"]
con.set_authorizer(None)
n=store.create_note(con,"Straße","A literal \"quoted\" OR phrase\nnew line 🌲🌳🌴",120)
assert found('"quoted"')==[n["id"]]
assert found("OR phrase")==[n["id"]]
assert found("new line")==[n["id"]]
assert found("🌲🌳🌴")==[n["id"]]
assert found("STRAẞE")==[n["id"]]
assert found("line",limit=1)==[n["id"]]
store.edit_note(con,n["id"],1,"Changed","fresh content",121)
assert found("quoted")==[]
assert found("fresh")==[n["id"]]
con.execute("CREATE TEMP TRIGGER fail_search_edit BEFORE UPDATE ON bodies BEGIN SELECT RAISE(ABORT,'injected'); END")
try:
    store.edit_note(con,n["id"],2,"Nope","ghost term",122)
except sqlite3.IntegrityError:
    pass
else:
    raise AssertionError("expected rollback")
assert found("fresh")==[n["id"]] and found("ghost term")==[]
con.execute("DROP TRIGGER fail_search_edit")
store.set_metadata(con,n["id"],2,["architecture"],True,123)
assert found("#architecture",favorites=True)==[n["id"]]
assert found("archit")==[n["id"]]
store.delete_note(con,n["id"],3,True)
assert found("fresh")==[] and found("#architecture")==[]
for i in range(40):
    store.create_note(con,"Blank "+str(i),"nothing" if i<39 else "QZ",200+i)
page=store.search(con,"qz")
assert page["items"]==[] and page["nextAfter"] is not None
assert found("qz",limit=1)==["n43"]
assert found("n",limit=1)==found("n",limit=100)
assert found("nothing",limit=7)==["n"+str(i) for i in range(4,43)]
refuse(lambda:store.search(con,"x"*161),"INVALID_SEARCH")
refuse(lambda:store.search(con,"a\x00b"),"INVALID_SEARCH")
assert con.execute("SELECT body FROM note_search LIMIT 1").fetchone()[0] is None
assert con.execute("PRAGMA integrity_check").fetchone()[0]=="ok"
con.close()
# Existing unmounted schema 1 is never silently upgraded.
con=sqlite3.connect(":memory:")
con.execute("PRAGMA user_version=1")
refuse(lambda:store.search(con,"anything"),"UNSUPPORTED_SCHEMA")
con.close()
print("Notes N3c: indexed literal search, exact tags, favorites, short-page traversal and index rollback PASS")
