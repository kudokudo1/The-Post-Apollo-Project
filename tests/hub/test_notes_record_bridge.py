#!/usr/bin/env python3
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
ROOT=Path(__file__).resolve().parents[2]
cmd=[sys.executable,"-I","-B",str(ROOT/"scripts/notes/record_bridge_fixture.py")]
p=Path(subprocess.check_output(cmd+["--new-fixture"],text=True,timeout=20).strip())
seq=0
def run(op,args,path=p):
    global seq
    seq+=1
    frame={"protocol":1,"requestId":str(seq),"operation":op,"args":args,"path":str(path)}
    proc=subprocess.run(cmd,input=json.dumps(frame)+"\n",text=True,capture_output=True,timeout=20)
    assert proc.returncode==0,(proc.returncode,proc.stderr)
    assert not proc.stderr
    result=json.loads(proc.stdout)
    assert result["requestId"]==str(seq) and result["operation"]==op and result["liveWriteReady"] is False
    return result
try:
    assert p.stat().st_mode&0o777==0o600
    assert run("catalog",{"after":0,"limit":10})["result"]["items"][0]["id"]=="n1"
    assert run("search",{"query":"searchable","after":0,"limit":10,"favorites":False})["result"]["items"][0]["id"]=="n1"
    assert "🌲" in run("detail",{"ident":"n1"})["result"]["body"]
    assert run("createFolder",{"parent":None,"name":"Work"})["result"]["id"]=="f1"
    created=run("create",{"title":"New","body":"text","now":100,"folder":"f1"})["result"]
    assert created=={"id":"n3","revision":1}
    assert run("edit",{"ident":"n3","revision":1,"title":"Edited","body":"new body","now":101})["result"]["revision"]==2
    assert run("edit",{"ident":"n3","revision":1,"title":"Stale","body":"bad","now":102})["error"]=="STALE_REVISION"
    assert run("metadata",{"ident":"n3","revision":2,"tags":["test"],"favorite":True,"now":102})["ok"]
    assert run("links",{"ident":"n3","revision":3,"links":["n1"],"now":103})["ok"]
    assert run("relationships",{"ident":"n1","after":0,"limit":10})["result"]["items"][0]["incoming"]
    assert run("delete",{"ident":"n3","revision":4,"confirmed":True})["error"]=="UNLINK_NOTE_FIRST"
    assert run("links",{"ident":"n3","revision":4,"links":[],"now":104})["ok"]
    assert run("move",{"ident":"n3","revision":5,"folder":None,"now":105})["ok"]
    assert run("renameFolder",{"ident":"f1","revision":1,"name":"Renamed"})["ok"]
    assert run("folders",{})["result"][0]["name"]=="Renamed"
    assert run("deleteFolder",{"ident":"f1","revision":2,"confirmed":True})["ok"]
    assert run("delete",{"ident":"n3","revision":6,"confirmed":True})["ok"]
    assert run("detail",{"ident":"n3"})["result"] is None

    view=run("editorView",{"ident":None})["result"]
    assert len(view["items"])==2 and view["detail"] is None
    assert all("body" not in row and "tags" in row and "links" in row for row in view["items"])
    view=run("editorView",{"ident":"n1"})["result"]
    assert view["detail"]["id"]=="n1" and "🌲" in view["detail"]["body"]

    assert run("catalog",{"after":0,"limit":10},"/tmp/notes.db")["error"]=="DISPOSABLE_FIXTURE_REQUIRED"
    assert run("detail",{"ident":"n1","unexpected":True})["error"]=="INVALID_ARGUMENTS"
finally:
    shutil.rmtree(p.parent)
for path in ("shell.qml","widgets/TasksW.qml","services/hub/ApolloHubNotesStore.qml"):
    assert "NotesRecordBridgeFixture" not in (ROOT/path).read_text()
print("N3d actual subprocess operations and fixture-only boundary PASS")

for pth in ("shell.qml","widgets/TasksW.qml","services/hub/ApolloHubNotesStore.qml"):
    assert "NotesRecordEditorAdapter" not in (ROOT/pth).read_text()
adapter=(ROOT/"services/hub/NotesRecordEditorAdapter.qml").read_text()
assert "COMMIT_READBACK_MISMATCH" in adapter and "liveWriteReady: false" in adapter
assert "NotesRecordBridgeFixture {" in adapter and "FileView {" not in adapter
harness=(ROOT/"NotesRecordEditorHarnessN3f.qml").read_text()
assert "ApolloHubNotesMini {" in harness and "notesStore:records" in harness

# The current shared editor refuses oversized catalogs instead of silently truncating.
import importlib.util
import sqlite3
spec=importlib.util.spec_from_file_location("storage",ROOT/"scripts/notes/record_storage_candidate.py")
storage=importlib.util.module_from_spec(spec)
spec.loader.exec_module(storage)
con=sqlite3.connect(":memory:")
storage.rehearse_import(con,{"version":1,"nextId":1,"notes":[]})
for i in range(101): storage.create_note(con,"Synthetic "+str(i),"body",i+1)
try: storage.editor_view(con)
except storage.Rejected as exc: assert str(exc)=="EDITOR_CATALOG_LIMIT"
else: raise AssertionError("catalog silently truncated")
con.close()
con=sqlite3.connect(":memory:")
storage.rehearse_import(con,{"version":1,"nextId":1,"notes":[]})
storage.create_note(con,"Large","x"*65537,1)
assert storage.editor_view(con)["items"][0]["title"]=="Large"
try: storage.editor_view(con,"n1")
except storage.Rejected as exc: assert str(exc)=="EDITOR_BODY_LIMIT"
else: raise AssertionError("body unexpectedly admitted")
con.close()
