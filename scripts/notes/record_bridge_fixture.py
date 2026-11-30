"""N3d disposable native subprocess bridge. Never opens the live notebook."""
import importlib.util
import json
import os
from pathlib import Path
import re
import sqlite3
import stat
import sys
import tempfile

spec=importlib.util.spec_from_file_location("notes_records",Path(__file__).with_name("record_storage_candidate.py"))
store=importlib.util.module_from_spec(spec)
spec.loader.exec_module(store)
MAX_FRAME=8*1024*1024
READS={"editorPage":(store.editor_page,("ident","folder","mode","query","favorites","after")),
       "editorRelationships":(store.editor_relationship_page,("ident","mode","query","after")),
       "editorView":(store.editor_view,("ident",)),
       "catalog":(store.catalog,("after","limit")),
       "detail":(store.note_detail,("ident",)),
       "search":(store.search,("query","after","limit","favorites")),
       "folders":(store.folder_catalog,()),
       "relationships":(store.relationship_catalog,("ident","after","limit"))}
WRITES={"create":(store.create_note,("title","body","now","folder")),
        "edit":(store.edit_note,("ident","revision","title","body","now")),
        "move":(store.move_note,("ident","revision","folder","now")),
        "metadata":(store.set_metadata,("ident","revision","tags","favorite","now")),
        "links":(store.set_links,("ident","revision","links","now")),
        "delete":(store.delete_note,("ident","revision","confirmed")),
        "createFolder":(store.create_folder,("parent","name")),
        "renameFolder":(store.rename_folder,("ident","revision","name")),
        "deleteFolder":(store.delete_folder,("ident","revision","confirmed"))}

def fixture():
    root=Path(tempfile.mkdtemp(prefix="pa-notes-n3d-",dir="/tmp"))
    path=root/"notes.db"
    fd=os.open(path,os.O_WRONLY|os.O_CREAT|os.O_EXCL|os.O_NOFOLLOW,0o600)
    os.close(fd)
    con=sqlite3.connect(path)
    try:
        store.rehearse_import(con,{"version":1,"nextId":3,"notes":[
            {"id":"n1","title":"Synthetic Forest","body":"# Synthetic document\nSearchable example 🌲","revision":1,"createdAtMs":1,"updatedAtMs":1},
            {"id":"n2","title":"Synthetic planning","body":"This is not personal data.","revision":1,"createdAtMs":2,"updatedAtMs":2}]})
    finally:
        con.close()
    (root/"fixture.marker").write_text("N3D disposable synthetic fixture\n",encoding="ascii")
    return str(path)

def safe_path(raw):
    if type(raw) is not str or not re.fullmatch(r"/tmp/pa-notes-n3d-[A-Za-z0-9_]+/notes\.db",raw):
        raise store.Rejected("DISPOSABLE_FIXTURE_REQUIRED")
    p=Path(raw)
    if p.resolve(strict=True)!=p:
        raise store.Rejected("UNSAFE_FIXTURE_PATH")
    for item,directory in ((p.parent,True),(p,False),(p.parent/"fixture.marker",False)):
        st=item.lstat()
        if (st.st_uid!=os.getuid() or (st.st_mode&0o077 and item.name!="fixture.marker")
                or (not stat.S_ISDIR(st.st_mode) if directory else not stat.S_ISREG(st.st_mode))
                or (not directory and st.st_nlink!=1)):
            raise store.Rejected("UNSAFE_FIXTURE_PATH")
    marker=p.parent/"fixture.marker"
    if marker.stat().st_size!=len(b"N3D disposable synthetic fixture\n") or marker.read_bytes()!=b"N3D disposable synthetic fixture\n":
        raise store.Rejected("DISPOSABLE_FIXTURE_REQUIRED")
    return p

def reply(token,op,ok,result=None,error=""):
    return {"protocol":1,"requestId":token,"operation":op,"ok":ok,
            "result":result,"error":error,"liveWriteReady":False}

def request(raw):
    if type(raw) is not dict or set(raw)!={"protocol","requestId","operation","args","path"}:
        raise store.Rejected("INVALID_REQUEST")
    token,op,args=raw["requestId"],raw["operation"],raw["args"]
    if (type(raw["protocol"]) is not int or raw["protocol"]!=1
            or type(token) is not str or not re.fullmatch(r"[1-9][0-9]{0,14}",token)
            or type(op) is not str or op not in READS.keys()|WRITES.keys() or type(args) is not dict):
        raise store.Rejected("INVALID_REQUEST")
    fn,keys=(READS|WRITES)[op]
    if set(args)!=set(keys):
        return reply(token,op,False,error="INVALID_ARGUMENTS")
    try:
        p=safe_path(raw["path"])
        con=sqlite3.connect(p.as_uri()+"?mode="+("rw" if op in WRITES else "ro"),uri=True,timeout=0.25)
        try:
            if op in READS: con.execute("PRAGMA query_only=ON")
            else: con.execute("PRAGMA synchronous=FULL")
            result=fn(con,**args)
        finally:
            con.close()
        return reply(token,op,True,result)
    except store.Rejected as e:
        return reply(token,op,False,error=str(e))

def main():
    if sys.argv[1:]==["--new-fixture"]:
        print(fixture())
        return 0
    if sys.argv[1:]:
        return 2
    try:
        raw=sys.stdin.buffer.readline(MAX_FRAME+1)
        if len(raw)>MAX_FRAME or not raw.endswith(b"\n"):
            return 2
        result=request(json.loads(raw))
        encoded=json.dumps(result,ensure_ascii=True,separators=(",",":"),allow_nan=False)
        if len(encoded)>MAX_FRAME:
            return 3
        print(encoded)
        return 0
    except (OSError,ValueError,TypeError,sqlite3.Error):
        # Ambiguous process/commit outcome: no success response, no auto retry.
        return 3

if __name__=="__main__":
    sys.exit(main())
