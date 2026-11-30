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

    assert run("editorPage",{"ident":"n1","folder":None,"mode":"folder","query":"","favorites":False,"after":0})["result"]["detail"]["id"]=="n1"
    assert run("editorRelationships",{"ident":"n1","mode":"all","query":"","after":0})["result"]["items"][0]["id"]=="n2"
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

# N3h: real bounded catalog, cross-page detail and relationship queries.
con=sqlite3.connect(":memory:")
storage.rehearse_import(con,{"version":1,"nextId":1,"notes":[]})
folder=storage.create_folder(con,None,"Work")["id"]
for i in range(125):
    storage.create_note(con,"Note "+str(i),"needle" if i==124 else "body",i+1,folder if i%2 else None)
storage.set_links(con,"n1",1,["n125"],200)
page=storage.editor_page(con,None,None,"graph","",False,0)
assert len(page["items"])==50 and page["total"]==125 and page["nextAfter"]==50
assert page["items"][0]["links"]==["n125"]
p2=storage.editor_page(con,"n125",None,"graph","",False,50)
assert p2["detail"]["id"]=="n125" and p2["items"][0]["id"]=="n51"
p3=storage.editor_page(con,None,None,"graph","",False,p2["nextAfter"])
assert len(p3["items"])==25 and p3["nextAfter"] is None
root=storage.editor_page(con,None,None,"folder","",False,0)
assert all(n["folderId"] is None for n in root["items"]) and root["nextAfter"]==99
child=storage.editor_page(con,None,folder,"folder","",False,0)
assert all(n["folderId"]==folder for n in child["items"])
found=storage.editor_page(con,None,None,"search","needle",False,0)
assert [n["id"] for n in found["items"]]==["n125"]
rels=storage.editor_relationship_page(con,"n125","related","",0)
assert rels["items"][0]["id"]=="n1" and rels["items"][0]["incoming"]
allrels=storage.editor_relationship_page(con,"n1","all","",0)
assert len(allrels["items"])==50 and allrels["nextAfter"]==51
assert storage.editor_relationship_page(con,"n1","all","Note 124",0)["items"][0]["outgoing"]
# Absence from a page is NOT deletion; explicit detail identity proves absence.
assert storage.editor_page(con,"n125",None,"folder","",False,0)["detail"] is not None
storage.set_links(con,"n1",2,[],201)
storage.delete_note(con,"n125",1,True)
missing=storage.editor_page(con,"n125",None,"folder","",False,0)
assert missing["detailId"]=="n125" and missing["detail"] is None and missing["total"]==124
con.close()
print("N3h bounded catalog, cross-page detail and global relationships PASS")

# N3i: large body through the actual paged editor contract; legacy view stays bounded.
con=sqlite3.connect(":memory:")
storage.rehearse_import(con,{"version":1,"nextId":1,"notes":[]})
body="🌲"*40000+"x"*300000
created=storage.create_note(con,"Long source",body,1)
view=storage.editor_page(con,created["id"],None,"folder","",False,0)
assert view["detail"]["body"]==body and "body" not in view["items"][0]
storage.edit_note(con,created["id"],1,"Edited",body+"tail",2)
assert storage.editor_page(con,created["id"],None,"folder","",False,0)["detail"]["body"]==body+"tail"
con.close()
