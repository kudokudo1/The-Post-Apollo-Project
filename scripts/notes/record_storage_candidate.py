"""N3a isolated Notes record-storage rehearsal. No runtime path or CLI.

The caller owns a disposable sqlite3.Connection. No live writer admission,
migration publication, automatic recovery, or access to Quickshell data.
"""
import hashlib
import json
import re
import sqlite3
from contextlib import contextmanager

MAX_ID = 1_000_000_000
MAX_TIME = 9007199254740991
MAX_BODY = 1_048_576  # candidate UTF-16 units, not an installed limit
MAX_NOTES = 10_000
SCHEMA = 2
SHORT_SCAN = 16

class Rejected(ValueError):
    pass

def integer(value, low, high):
    return type(value) is int and low <= value <= high

def units(value):
    try:
        return len(value.encode("utf-16-le")) // 2
    except (AttributeError, UnicodeError):
        raise Rejected("INVALID_TEXT") from None

def text_ok(value, maximum, body=False):
    if type(value) is not str or units(value) > maximum:
        return False
    if body:
        return not re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]", value)
    return bool(value) and value.strip() == value and not re.search(r"[\x00-\x1f\x7f]", value)

def identifier(value, prefix):
    return (type(value) is str and re.fullmatch(prefix+r"[1-9][0-9]{0,9}", value)
            and int(value[1:]) <= MAX_ID)

def canonical(document):
    # Input is the detached, validated legacy policy projection, NOT a path.
    # Strict subset: reject malformed/unencodable strings, never repair them.
    if type(document) is not dict or not integer(document.get("version"),1,4):
        raise Rejected("INVALID_VERSION")
    v=document["version"]
    notes=document.get("notes")
    folders=document.get("folders",[]) if v>=2 else []
    next_folder=document.get("nextFolderId",1) if v>=2 else 1
    if (type(notes) is not list or len(notes)>100 or type(folders) is not list
            or len(folders)>100 or not integer(document.get("nextId"),1,MAX_ID)
            or not integer(next_folder,1,MAX_ID)):
        raise Rejected("INVALID_LEGACY_BOUNDS")
    fs={}
    siblings=set()
    for f in folders:
        if (type(f) is not dict or not identifier(f.get("id"),"f")
                or not text_ok(f.get("name"),80) or "/" in f["name"] or "\\" in f["name"]
                or f["name"] in (".","..") or not integer(f.get("revision"),1,MAX_ID)
                or "parentId" not in f or int(f["id"][1:])>=next_folder):
            raise Rejected("INVALID_FOLDER")
        parent=f["parentId"]
        if parent is not None and not identifier(parent,"f"):
            raise Rejected("INVALID_FOLDER")
        key=(parent,f["name"].lower())
        if f["id"] in fs or key in siblings:
            raise Rejected("DUPLICATE_FOLDER")
        siblings.add(key)
        fs[f["id"]]={k:f[k] for k in ("id","name","parentId","revision")}
    for ident in fs:
        trail=set()
        while ident is not None:
            if ident not in fs or ident in trail or len(trail)>=8:
                raise Rejected("INVALID_FOLDER_TREE")
            trail.add(ident)
            ident=fs[ident]["parentId"]
    rows=[]
    ids=set()
    for n in notes:
        if (type(n) is not dict or not identifier(n.get("id"),"n") or n["id"] in ids
                or int(n["id"][1:])>=document["nextId"] or not text_ok(n.get("title"),120)
                or not text_ok(n.get("body"),65536,True)
                or not integer(n.get("revision"),1,MAX_ID)
                or not integer(n.get("createdAtMs"),1,MAX_TIME)
                or not integer(n.get("updatedAtMs"),n["createdAtMs"],MAX_TIME)):
            raise Rejected("INVALID_NOTE")
        folder=n.get("folderId") if v>=2 else None
        if v>=2 and ("folderId" not in n or (folder is not None and
                (not identifier(folder,"f") or folder not in fs))):
            raise Rejected("INVALID_NOTE_FOLDER")
        favorite=n.get("favorite") if v>=3 else False
        tags=n.get("tags") if v>=3 else []
        links=n.get("links") if v>=4 else []
        if (type(favorite) is not bool or type(tags) is not list or len(tags)>12
                or any(not text_ok(t,32) or t.lower()!=t or "," in t or "#" in t for t in tags)
                or len(set(tags))!=len(tags)):
            raise Rejected("INVALID_NOTE_METADATA")
        if (type(links) is not list or len(links)>32
                or any(not identifier(t,"n") or t==n["id"] for t in links)
                or len(set(links))!=len(links)):
            raise Rejected("INVALID_LINKS")
        ids.add(n["id"])
        rows.append({**{k:n[k] for k in ("id","title","body","revision","createdAtMs","updatedAtMs")},
                     "folderId":folder,"favorite":favorite,"tags":list(tags),"links":list(links)})
    if any(t not in ids for n in rows for t in n["links"]):
        raise Rejected("UNKNOWN_LINK_TARGET")
    return {"version":4,"nextId":document["nextId"],"nextFolderId":next_folder,
            "folders":list(fs.values()),"notes":rows}

def digest(value):
    return hashlib.sha256(json.dumps(value,ensure_ascii=False,sort_keys=True,
        separators=(",",":"),allow_nan=False).encode("utf-8")).hexdigest()

DDL=(
    "CREATE TABLE meta (id INTEGER PRIMARY KEY CHECK(id=1), next_note INTEGER NOT NULL, next_folder INTEGER NOT NULL, source_hash TEXT NOT NULL)",
    "CREATE TABLE folders (id TEXT PRIMARY KEY, name TEXT NOT NULL, parent TEXT REFERENCES folders(id) DEFERRABLE INITIALLY DEFERRED, revision INTEGER NOT NULL, position INTEGER NOT NULL UNIQUE)",
    "CREATE TABLE notes (id TEXT PRIMARY KEY, ordinal INTEGER UNIQUE NOT NULL, title TEXT NOT NULL, folder TEXT REFERENCES folders(id), favorite INTEGER NOT NULL CHECK(favorite IN (0,1)), revision INTEGER NOT NULL, created INTEGER NOT NULL, updated INTEGER NOT NULL)",
    "CREATE TABLE bodies (id TEXT PRIMARY KEY REFERENCES notes(id) ON DELETE CASCADE, body TEXT NOT NULL)",
    "CREATE TABLE tags (note TEXT REFERENCES notes(id) ON DELETE CASCADE, tag TEXT NOT NULL, position INTEGER NOT NULL, PRIMARY KEY(note,tag), UNIQUE(note,position))",
    "CREATE TABLE links (source TEXT REFERENCES notes(id), target TEXT REFERENCES notes(id), position INTEGER NOT NULL, PRIMARY KEY(source,target), UNIQUE(source,position), CHECK(source<>target))",
    "CREATE INDEX notes_recent ON notes(updated DESC, ordinal DESC)",
    "CREATE INDEX notes_folder_recent ON notes(folder,updated DESC,ordinal DESC)",
    "CREATE INDEX tags_lookup ON tags(tag,note)",
    "CREATE INDEX links_backlink ON links(target,source)",
    "CREATE VIRTUAL TABLE note_search USING fts5(title, body, content='', tokenize='trigram case_sensitive 1')",
)

def check_connection(con):
    if not isinstance(con,sqlite3.Connection) or con.in_transaction:
        raise Rejected("IDLE_CALLER_CONNECTION_REQUIRED")
    con.execute("PRAGMA foreign_keys=ON")
    if con.execute("PRAGMA foreign_keys").fetchone()[0]!=1:
        raise Rejected("FOREIGN_KEYS_REQUIRED")

@contextmanager
def transaction(con, write=False):
    check_connection(con)
    con.execute("BEGIN IMMEDIATE" if write else "BEGIN")
    try:
        yield
        con.commit()
    except BaseException:
        con.rollback()
        raise

def require_schema(con):
    if con.execute("PRAGMA user_version").fetchone()[0]!=SCHEMA:
        raise Rejected("UNSUPPORTED_SCHEMA")

def reconstruct(con):
    # Test-only full parity check; never used by normal catalog/edit path.
    meta=con.execute("SELECT next_note,next_folder FROM meta WHERE id=1").fetchone()
    if meta is None:
        raise Rejected("MISSING_META")
    folders=[dict(zip(("id","name","parentId","revision"),row)) for row in
             con.execute("SELECT id,name,parent,revision FROM folders ORDER BY position")]
    notes=[]
    for row in con.execute("SELECT n.id,n.title,b.body,n.revision,n.created,n.updated,n.folder,n.favorite FROM notes n JOIN bodies b ON b.id=n.id ORDER BY n.ordinal"):
        n=dict(zip(("id","title","body","revision","createdAtMs","updatedAtMs","folderId","favorite"),row))
        n["favorite"]=bool(n["favorite"])
        n["tags"]=[t[0] for t in con.execute("SELECT tag FROM tags WHERE note=? ORDER BY position",(n["id"],))]
        n["links"]=[t[0] for t in con.execute("SELECT target FROM links WHERE source=? ORDER BY position",(n["id"],))]
        notes.append(n)
    return {"version":4,"nextId":meta[0],"nextFolderId":meta[1],"folders":folders,"notes":notes}

def index_add(con,ordinal,title,body):
    con.execute("INSERT INTO note_search(rowid,title,body) VALUES(?,?,?)",
                (ordinal,title.lower(),body.lower()))

def index_remove(con,ordinal,title,body):
    # FTS5 contentless deletion requires the exact previous indexed values.
    con.execute("INSERT INTO note_search(note_search,rowid,title,body) VALUES('delete',?,?,?)",
                (ordinal,title.lower(),body.lower()))

def rehearse_import(con, legacy):
    model=canonical(legacy)
    source_hash=digest(model)
    with transaction(con,True):
        if con.execute("PRAGMA user_version").fetchone()[0]!=0 or con.execute(
                "SELECT 1 FROM sqlite_master WHERE name NOT LIKE 'sqlite_%' LIMIT 1").fetchone():
            raise Rejected("EMPTY_CANDIDATE_REQUIRED")
        for ddl in DDL:
            con.execute(ddl)
        con.execute("INSERT INTO meta VALUES(1,?,?,?)",(model["nextId"],model["nextFolderId"],source_hash))
        for i,f in enumerate(model["folders"]):
            con.execute("INSERT INTO folders VALUES(?,?,?,?,?)",(f["id"],f["name"],f["parentId"],f["revision"],i))
        for n in model["notes"]:
            con.execute("INSERT INTO notes VALUES(?,?,?,?,?,?,?,?)",(n["id"],int(n["id"][1:]),n["title"],n["folderId"],int(n["favorite"]),n["revision"],n["createdAtMs"],n["updatedAtMs"]))
            con.execute("INSERT INTO bodies VALUES(?,?)",(n["id"],n["body"]))
            index_add(con,int(n["id"][1:]),n["title"],n["body"])
            con.executemany("INSERT INTO tags VALUES(?,?,?)",[(n["id"],t,i) for i,t in enumerate(n["tags"])])
        for n in model["notes"]:
            con.executemany("INSERT INTO links VALUES(?,?,?)",[(n["id"],t,i) for i,t in enumerate(n["links"])])
        # Legacy order is insertion order by monotonic ID in the live writer.
        # If supplied data was reordered, refuse rather than silently normalize.
        if reconstruct(con)!=model or con.execute("PRAGMA foreign_key_check").fetchone():
            raise Rejected("IMPORT_PARITY_FAILED")
        con.execute("PRAGMA user_version=2")
    return {"notes":len(model["notes"]),"folders":len(model["folders"]),
            "sourceModelSha256":source_hash,"writeReady":False}

def catalog(con, after=0, limit=100):
    if not integer(after,0,MAX_ID) or not integer(limit,1,100):
        raise Rejected("INVALID_PAGE")
    with transaction(con):
        require_schema(con)
        # Stable ID cursor; never SELECT a body for catalog traversal.
        rows=con.execute("SELECT id,title,folder,favorite,revision,created,updated,ordinal FROM notes WHERE ordinal>? ORDER BY ordinal LIMIT ?",(after,limit+1)).fetchall()
        more=len(rows)>limit
        return {"items":[dict(zip(("id","title","folderId","favorite","revision","createdAtMs","updatedAtMs"),(*r[:3],bool(r[3]),*r[4:7]))) for r in rows[:limit]],
                "nextAfter":rows[limit-1][7] if more else None}

def read_body(con, ident):
    with transaction(con):
        require_schema(con)
        row=con.execute("SELECT n.revision,b.body FROM notes n JOIN bodies b ON b.id=n.id WHERE n.id=?",(ident,)).fetchone()
        return None if row is None else {"id":ident,"revision":row[0],"body":row[1]}

def create_note(con,title,body,now,folder=None):
    if not text_ok(title,120) or not text_ok(body,MAX_BODY,True) or not integer(now,1,MAX_TIME):
        raise Rejected("INVALID_NOTE")
    with transaction(con,True):
        require_schema(con)
        row=con.execute("SELECT next_note FROM meta WHERE id=1").fetchone()
        if row is None or not integer(row[0],1,MAX_ID-1):
            raise Rejected("ID_EXHAUSTED")
        if con.execute("SELECT count(*) FROM notes").fetchone()[0]>=MAX_NOTES:
            raise Rejected("CAPACITY")
        require_folder(con,folder)
        ordinal=row[0]
        ident="n"+str(ordinal)
        con.execute("INSERT INTO notes VALUES(?,?,?,?,0,1,?,?)",(ident,ordinal,title,folder,now,now))
        con.execute("INSERT INTO bodies VALUES(?,?)",(ident,body))
        index_add(con,ordinal,title,body)
        con.execute("UPDATE meta SET next_note=? WHERE id=1",(ordinal+1,))
    return {"id":ident,"revision":1}

def edit_note(con,ident,revision,title,body,now):
    with transaction(con,True):
        return _edit_note(con,ident,revision,title,body,now)


def _edit_note(con,ident,revision,title,body,now):
    """Existing edit mechanism for a caller-owned candidate transaction."""
    if not con.in_transaction:
        raise Rejected("OWNER_TRANSACTION_REQUIRED")
    if (not identifier(ident,"n") or not integer(revision,1,MAX_ID-1)
            or not text_ok(title,120) or not text_ok(body,MAX_BODY,True)):
        raise Rejected("INVALID_EDIT")
    require_schema(con)
    row=con.execute("SELECT revision,updated,title FROM notes WHERE id=?",(ident,)).fetchone()
    if row is None or row[0]!=revision:
        raise Rejected("STALE_REVISION")
    if not integer(now,row[1],MAX_TIME):
        raise Rejected("INVALID_TIME")
    current=con.execute("SELECT body FROM bodies WHERE id=?",(ident,)).fetchone()
    if current is None:
        raise Rejected("BODY_MISSING")
    if row[2]==title and current[0]==body:
        raise Rejected("NO_CHANGE")
    index_remove(con,int(ident[1:]),row[2],current[0])
    con.execute("UPDATE notes SET title=?,revision=revision+1,updated=? WHERE id=? AND revision=?",(title,now,ident,revision))
    if current[0]!=body:
        con.execute("UPDATE bodies SET body=? WHERE id=?",(body,ident))
    index_add(con,int(ident[1:]),title,body)
    return {"id":ident,"revision":revision+1}


# N3b: all explicit live notebook mutation families, on the same candidate.
# No additional storage owner or default path.
def require_folder(con, folder):
    if folder is not None and (not identifier(folder,"f") or
            con.execute("SELECT 1 FROM folders WHERE id=?",(folder,)).fetchone() is None):
        raise Rejected("UNKNOWN_FOLDER")

def folder_name(name):
    if type(name) is not str:
        raise Rejected("INVALID_FOLDER_NAME")
    name=name.strip()
    if not text_ok(name,80) or name in (".","..") or "/" in name or "\\" in name:
        raise Rejected("INVALID_FOLDER_NAME")
    return name

def folder_row(con,ident,revision):
    if not identifier(ident,"f"):
        raise Rejected("UNKNOWN_FOLDER")
    row=con.execute("SELECT name,parent,revision FROM folders WHERE id=?",(ident,)).fetchone()
    if row is None:
        raise Rejected("UNKNOWN_FOLDER")
    if not integer(revision,1,MAX_ID) or row[2]!=revision:
        raise Rejected("STALE_REVISION")
    return row

def unique_sibling(con,parent,name,exclude=None):
    for ident, existing in con.execute("SELECT id,name FROM folders WHERE parent IS ?",(parent,)):
        if ident!=exclude and existing.lower()==name.lower():
            raise Rejected("DUPLICATE_FOLDER")

def create_folder(con,parent,name):
    name=folder_name(name)
    with transaction(con,True):
        require_schema(con)
        require_folder(con,parent)
        unique_sibling(con,parent,name)
        seen=set()
        cursor=parent
        while cursor is not None:
            if cursor in seen or len(seen)>=8:
                raise Rejected("FOLDER_DEPTH_LIMIT")
            seen.add(cursor)
            row=con.execute("SELECT parent FROM folders WHERE id=?",(cursor,)).fetchone()
            if row is None:
                raise Rejected("INVALID_FOLDER_TREE")
            cursor=row[0]
        if len(seen)>=8:
            raise Rejected("FOLDER_DEPTH_LIMIT")
        if con.execute("SELECT count(*) FROM folders").fetchone()[0]>=100:
            raise Rejected("FOLDER_CAPACITY")
        meta=con.execute("SELECT next_folder FROM meta WHERE id=1").fetchone()
        if meta is None or not integer(meta[0],1,MAX_ID-1):
            raise Rejected("FOLDER_ID_EXHAUSTED")
        ident="f"+str(meta[0])
        position=con.execute("SELECT coalesce(max(position),-1)+1 FROM folders").fetchone()[0]
        con.execute("INSERT INTO folders VALUES(?,?,?,1,?)",(ident,name,parent,position))
        con.execute("UPDATE meta SET next_folder=? WHERE id=1",(meta[0]+1,))
    return {"id":ident,"revision":1}

def rename_folder(con,ident,revision,name):
    name=folder_name(name)
    with transaction(con,True):
        require_schema(con)
        current=folder_row(con,ident,revision)
        if current[0]==name:
            raise Rejected("NO_CHANGE")
        if revision>=MAX_ID:
            raise Rejected("REVISION_EXHAUSTED")
        unique_sibling(con,current[1],name,ident)
        con.execute("UPDATE folders SET name=?,revision=revision+1 WHERE id=?",(name,ident))
    return {"id":ident,"revision":revision+1}

def delete_folder(con,ident,revision,confirmed):
    if confirmed is not True:
        raise Rejected("CONFIRM_REQUIRED")
    with transaction(con,True):
        require_schema(con)
        folder_row(con,ident,revision)
        if (con.execute("SELECT 1 FROM folders WHERE parent=?",(ident,)).fetchone()
                or con.execute("SELECT 1 FROM notes WHERE folder=?",(ident,)).fetchone()):
            raise Rejected("FOLDER_NOT_EMPTY")
        con.execute("DELETE FROM folders WHERE id=?",(ident,))
    return {"id":ident,"deleted":True}

def note_row(con,ident,revision,now=None,advance=True):
    if not identifier(ident,"n"):
        raise Rejected("UNKNOWN_ID")
    row=con.execute("SELECT revision,updated,folder,favorite FROM notes WHERE id=?",(ident,)).fetchone()
    if row is None:
        raise Rejected("UNKNOWN_ID")
    if not integer(revision,1,MAX_ID) or row[0]!=revision:
        raise Rejected("STALE_REVISION")
    if advance and revision>=MAX_ID:
        raise Rejected("REVISION_EXHAUSTED")
    if advance and not integer(now,row[1],MAX_TIME):
        raise Rejected("INVALID_TIME")
    return row

def move_note(con,ident,revision,folder,now):
    with transaction(con,True):
        require_schema(con)
        row=note_row(con,ident,revision,now)
        require_folder(con,folder)
        if row[2]==folder:
            raise Rejected("NO_CHANGE")
        con.execute("UPDATE notes SET folder=?,revision=revision+1,updated=? WHERE id=?",(folder,now,ident))
    return {"id":ident,"revision":revision+1}

def set_metadata(con,ident,revision,tags,favorite,now):
    if (type(favorite) is not bool or type(tags) is not list or len(tags)>12
            or any(not text_ok(t,32) or t.lower()!=t or "," in t or "#" in t for t in tags)
            or len(set(tags))!=len(tags)):
        raise Rejected("INVALID_NOTE_METADATA")
    with transaction(con,True):
        require_schema(con)
        row=note_row(con,ident,revision,now)
        old=[r[0] for r in con.execute("SELECT tag FROM tags WHERE note=? ORDER BY position",(ident,))]
        if old==tags and bool(row[3])==favorite:
            raise Rejected("NO_CHANGE")
        if old!=tags:
            con.execute("DELETE FROM tags WHERE note=?",(ident,))
            con.executemany("INSERT INTO tags VALUES(?,?,?)",[(ident,t,i) for i,t in enumerate(tags)])
        con.execute("UPDATE notes SET favorite=?,revision=revision+1,updated=? WHERE id=?",(int(favorite),now,ident))
    return {"id":ident,"revision":revision+1}

def set_links(con,ident,revision,links,now):
    if (type(links) is not list or len(links)>32
            or any(not identifier(t,"n") or t==ident for t in links)
            or len(set(links))!=len(links)):
        raise Rejected("INVALID_NOTE_LINKS")
    with transaction(con,True):
        require_schema(con)
        note_row(con,ident,revision,now)
        for target in links:
            if con.execute("SELECT 1 FROM notes WHERE id=?",(target,)).fetchone() is None:
                raise Rejected("UNKNOWN_LINK_TARGET")
        old=[r[0] for r in con.execute("SELECT target FROM links WHERE source=? ORDER BY position",(ident,))]
        if old==links:
            raise Rejected("NO_CHANGE")
        con.execute("DELETE FROM links WHERE source=?",(ident,))
        con.executemany("INSERT INTO links VALUES(?,?,?)",[(ident,t,i) for i,t in enumerate(links)])
        con.execute("UPDATE notes SET revision=revision+1,updated=? WHERE id=?",(now,ident))
    return {"id":ident,"revision":revision+1}

def delete_note(con,ident,revision,confirmed):
    if confirmed is not True:
        raise Rejected("CONFIRM_REQUIRED")
    with transaction(con,True):
        require_schema(con)
        note_row(con,ident,revision,advance=False)
        if (con.execute("SELECT 1 FROM links WHERE source=?",(ident,)).fetchone()
                or con.execute("SELECT 1 FROM links WHERE target=?",(ident,)).fetchone()):
            raise Rejected("UNLINK_NOTE_FIRST")
        old=con.execute("SELECT n.ordinal,n.title,b.body FROM notes n JOIN bodies b ON b.id=n.id WHERE n.id=?",(ident,)).fetchone()
        if old is None:
            raise Rejected("BODY_MISSING")
        index_remove(con,*old)
        con.execute("DELETE FROM notes WHERE id=?",(ident,))
    return {"id":ident,"deleted":True}

def _folder_catalog(con):
    return [dict(zip(("id","name","parentId","revision","total","children"),row))
            for row in con.execute("""
    WITH RECURSIVE descendants(root,id) AS (
        SELECT id,id FROM folders
        UNION
        SELECT d.root,f.id FROM descendants d JOIN folders f ON f.parent=d.id
    )
    SELECT f.id,f.name,f.parent,f.revision,
        (SELECT count(*) FROM descendants d JOIN notes n ON n.folder=d.id WHERE d.root=f.id),
        (SELECT count(*) FROM folders c WHERE c.parent=f.id)
    FROM folders f ORDER BY f.position
    """)]

def _note_detail(con,ident):
    row=con.execute("SELECT n.id,n.title,b.body,n.revision,n.created,n.updated,n.folder,n.favorite FROM notes n JOIN bodies b ON b.id=n.id WHERE n.id=?",(ident,)).fetchone()
    if row is None:
        return None
    result=dict(zip(("id","title","body","revision","createdAtMs","updatedAtMs","folderId","favorite"),row))
    result["favorite"]=bool(result["favorite"])
    result["tags"]=[r[0] for r in con.execute("SELECT tag FROM tags WHERE note=? ORDER BY position",(ident,))]
    result["links"]=[r[0] for r in con.execute("SELECT target FROM links WHERE source=? ORDER BY position",(ident,))]
    return result

def folder_catalog(con):
    with transaction(con):
        require_schema(con)
        return _folder_catalog(con)

def note_detail(con,ident):
    with transaction(con):
        require_schema(con)
        return _note_detail(con,ident)

def editor_view(con,ident=None):
    """Complete compact projection for the existing 100-note editor only."""
    if ident is not None and not identifier(ident,"n"):
        raise Rejected("UNKNOWN_ID")
    with transaction(con):
        require_schema(con)
        rows=con.execute("SELECT id,title,folder,favorite,revision,updated FROM notes ORDER BY updated DESC,revision DESC,id LIMIT 101").fetchall()
        if len(rows)>100:
            raise Rejected("EDITOR_CATALOG_LIMIT")
        items=[]
        for n in rows:
            items.append({"id":n[0],"title":n[1],"folderId":n[2],"favorite":bool(n[3]),
                "revision":n[4],"updatedAtMs":n[5],"preview":"",
                "tags":[t[0] for t in con.execute("SELECT tag FROM tags WHERE note=? ORDER BY position",(n[0],))],
                "links":[t[0] for t in con.execute("SELECT target FROM links WHERE source=? ORDER BY position",(n[0],))]})
        detail=_note_detail(con,ident) if ident is not None else None
        if detail is not None and units(detail["body"])>65536:
            raise Rejected("EDITOR_BODY_LIMIT")
        return {"items":items,"folders":_folder_catalog(con),"detail":detail}

def relationship_catalog(con,ident,after=0,limit=100):
    if not identifier(ident,"n") or not integer(after,0,MAX_ID) or not integer(limit,1,100):
        raise Rejected("INVALID_PAGE")
    with transaction(con):
        require_schema(con)
        if con.execute("SELECT 1 FROM notes WHERE id=?",(ident,)).fetchone() is None:
            raise Rejected("UNKNOWN_ID")
        rows=con.execute("""
          SELECT n.id,n.title,n.folder,n.ordinal,
            EXISTS(SELECT 1 FROM links WHERE source=? AND target=n.id),
            EXISTS(SELECT 1 FROM links WHERE source=n.id AND target=?)
          FROM notes n WHERE n.ordinal>? AND
            (n.id IN (SELECT target FROM links WHERE source=?) OR
             n.id IN (SELECT source FROM links WHERE target=?))
          ORDER BY n.ordinal LIMIT ?
        """,(ident,ident,after,ident,ident,limit+1)).fetchall()
        return {"items":[{"id":r[0],"title":r[1],"folderId":r[2],
                    "outgoing":bool(r[4]),"incoming":bool(r[5])} for r in rows[:limit]],
                "nextAfter":rows[limit-1][3] if len(rows)>limit else None}


# Search returns detached metadata, never body text or FTS snippets.
# The title/body index is contentless; tags retain their existing SQL rows.
def _search_rows(rows,limit):
    more=len(rows)>limit
    return {"items":[dict(zip(("id","title","folderId","favorite","revision","createdAtMs","updatedAtMs"),
                  (*r[:3],bool(r[3]),*r[4:7]))) for r in rows[:limit]],
            "nextAfter":rows[limit-1][7] if more else None}

def _search(con,query,after=0,limit=100,favorites=False):
    if (type(query) is not str or units(query)>160 or "\x00" in query or
            not integer(after,0,MAX_ID) or not integer(limit,1,100) or type(favorites) is not bool):
        raise Rejected("INVALID_SEARCH")
    term=query.strip().lower()
    columns="n.id,n.title,n.folder,n.favorite,n.revision,n.created,n.updated,n.ordinal"
    condition="n.ordinal>? AND (?=0 OR n.favorite=1)"
    if not term:
        return _search_rows(con.execute(
            "SELECT "+columns+" FROM notes n WHERE "+condition+" ORDER BY n.ordinal LIMIT ?",
            (after,int(favorites),limit+1)).fetchall(),limit)
    if term.startswith("#"):
        return _search_rows(con.execute(
            "SELECT "+columns+" FROM notes n WHERE "+condition+
            " AND n.id IN (SELECT note FROM tags WHERE tag=?) ORDER BY n.ordinal LIMIT ?",
            (after,int(favorites),term[1:].strip(),limit+1)).fetchall(),limit)
    if len(term)>=3:
        # Quoted FTS phrase: punctuation/operators are literal, not query syntax.
        phrase='"'+term.replace('"','""')+'"'
        rows=con.execute("SELECT "+columns+" FROM notes n WHERE "+condition+
            " AND (n.ordinal IN (SELECT rowid FROM note_search WHERE note_search MATCH ?)"
            " OR n.id IN (SELECT note FROM tags WHERE instr(tag,?)>0)) ORDER BY n.ordinal LIMIT ?",
            (after,int(favorites),phrase,term,limit+1)).fetchall()
        return _search_rows(rows,limit)
    # Trigram cannot match one/two code points. Read at most 16 candidate
    # bodies per call; advance across nonmatches, even on an empty page.
    candidates=con.execute("SELECT "+columns+" FROM notes n WHERE "+condition+
        " ORDER BY n.ordinal LIMIT ?",(after,int(favorites),SHORT_SCAN+1)).fetchall()
    matches=[]
    scanned=after
    for row in candidates[:SHORT_SCAN]:
        ident=row[0]
        body=con.execute("SELECT body FROM bodies WHERE id=?",(ident,)).fetchone()
        if body is None:
            raise Rejected("BODY_MISSING")
        tagmatch=con.execute("SELECT 1 FROM tags WHERE note=? AND instr(tag,?)>0",(ident,term)).fetchone()
        if term in row[1].lower() or term in body[0].lower() or tagmatch:
            if len(matches)==limit:
                # Do not consume the first unreturned match.
                return {**_search_rows(matches,limit),"nextAfter":scanned}
            matches.append(row)
        scanned=row[7]
    return {**_search_rows(matches,limit),
            "nextAfter":scanned if len(candidates)>SHORT_SCAN else None}

def search(con,query,after=0,limit=100,favorites=False):
    with transaction(con):
        require_schema(con)
        return _search(con,query,after,limit,favorites)

def editor_page(con,ident,folder,mode,query,favorites,after):
    """Bounded page and independent target detail, one consistent read transaction."""
    if (ident is not None and not identifier(ident,"n")) or mode not in ("folder","search","graph"):
        raise Rejected("INVALID_EDITOR_PAGE")
    if not integer(after,0,MAX_ID) or type(favorites) is not bool or type(query) is not str:
        raise Rejected("INVALID_EDITOR_PAGE")
    with transaction(con):
        require_schema(con)
        if mode=="folder":
            require_folder(con,folder)
        if mode=="search":
            page=_search(con,query,after,50,favorites)
            ids=[n["id"] for n in page["items"]]
            next_after=page["nextAfter"]
        else:
            clause="ordinal>?"
            args=[after]
            if mode=="folder":
                clause+=" AND folder IS ?"
                args.append(folder)
            rows=con.execute("SELECT id,ordinal FROM notes WHERE "+clause+" ORDER BY ordinal LIMIT 51",args).fetchall()
            ids=[n[0] for n in rows[:50]]
            next_after=rows[49][1] if len(rows)>50 else None
        items=[]
        for id in ids:
            n=con.execute("SELECT id,title,folder,favorite,revision,updated FROM notes WHERE id=?",(id,)).fetchone()
            items.append({"id":n[0],"title":n[1],"folderId":n[2],"favorite":bool(n[3]),
                "revision":n[4],"updatedAtMs":n[5],"preview":"",
                "tags":[t[0] for t in con.execute("SELECT tag FROM tags WHERE note=? ORDER BY position",(id,))],
                "links":[t[0] for t in con.execute("SELECT target FROM links WHERE source=? ORDER BY position",(id,))]})
        detail=_note_detail(con,ident) if ident is not None else None
        if detail is not None and units(detail["body"])>MAX_BODY:
            raise Rejected("EDITOR_BODY_LIMIT")
        return {"items":items,"folders":_folder_catalog(con),"detail":detail,
                "detailId":ident,"total":con.execute("SELECT count(*) FROM notes").fetchone()[0],
                "nextAfter":next_after}

def editor_relationship_page(con,ident,mode,query,after):
    if (not identifier(ident,"n") or mode not in ("all","related")
            or type(query) is not str or units(query)>160 or not integer(after,0,MAX_ID)):
        raise Rejected("INVALID_RELATIONSHIP_PAGE")
    with transaction(con):
        require_schema(con)
        if con.execute("SELECT 1 FROM notes WHERE id=?",(ident,)).fetchone() is None:
            raise Rejected("UNKNOWN_ID")
        # Bound title matching to metadata; no body reads or global model load.
        con.create_function("notes_lower",1,lambda s:s.lower(),deterministic=True)
        rows=con.execute("""
          SELECT n.id,n.title,n.folder,n.ordinal,
            EXISTS(SELECT 1 FROM links WHERE source=? AND target=n.id),
            EXISTS(SELECT 1 FROM links WHERE source=n.id AND target=?)
          FROM notes n WHERE n.id<>? AND n.ordinal>? AND
            (?='all' OR n.id IN (SELECT target FROM links WHERE source=?) OR
             n.id IN (SELECT source FROM links WHERE target=?))
            AND instr(notes_lower(n.title),?)>0
          ORDER BY n.ordinal LIMIT 51
        """,(ident,ident,ident,after,mode,ident,ident,query.strip().lower())).fetchall()
        # SQLite instr(x,'') is 1.
        return {"items":[{"id":r[0],"title":r[1],"folderId":r[2],"outgoing":bool(r[4]),"incoming":bool(r[5])} for r in rows[:50]],
                "nextAfter":rows[49][3] if len(rows)>50 else None}
