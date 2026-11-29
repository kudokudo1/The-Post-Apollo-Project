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
SCHEMA = 1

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
            con.executemany("INSERT INTO tags VALUES(?,?,?)",[(n["id"],t,i) for i,t in enumerate(n["tags"])])
        for n in model["notes"]:
            con.executemany("INSERT INTO links VALUES(?,?,?)",[(n["id"],t,i) for i,t in enumerate(n["links"])])
        # Legacy order is insertion order by monotonic ID in the live writer.
        # If supplied data was reordered, refuse rather than silently normalize.
        if reconstruct(con)!=model or con.execute("PRAGMA foreign_key_check").fetchone():
            raise Rejected("IMPORT_PARITY_FAILED")
        con.execute("PRAGMA user_version=1")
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

def create_note(con,title,body,now):
    if not text_ok(title,120) or not text_ok(body,MAX_BODY,True) or not integer(now,1,MAX_TIME):
        raise Rejected("INVALID_NOTE")
    with transaction(con,True):
        require_schema(con)
        row=con.execute("SELECT next_note FROM meta WHERE id=1").fetchone()
        if row is None or not integer(row[0],1,MAX_ID-1):
            raise Rejected("ID_EXHAUSTED")
        if con.execute("SELECT count(*) FROM notes").fetchone()[0]>=MAX_NOTES:
            raise Rejected("CAPACITY")
        ordinal=row[0]
        ident="n"+str(ordinal)
        con.execute("INSERT INTO notes VALUES(?,?,?,NULL,0,1,?,?)",(ident,ordinal,title,now,now))
        con.execute("INSERT INTO bodies VALUES(?,?)",(ident,body))
        con.execute("UPDATE meta SET next_note=? WHERE id=1",(ordinal+1,))
    return {"id":ident,"revision":1}

def edit_note(con,ident,revision,title,body,now):
    if (not identifier(ident,"n") or not integer(revision,1,MAX_ID-1)
            or not text_ok(title,120) or not text_ok(body,MAX_BODY,True)):
        raise Rejected("INVALID_EDIT")
    with transaction(con,True):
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
        con.execute("UPDATE notes SET title=?,revision=revision+1,updated=? WHERE id=? AND revision=?",(title,now,ident,revision))
        if current[0]!=body:
            con.execute("UPDATE bodies SET body=? WHERE id=?",(body,ident))
    return {"id":ident,"revision":revision+1}
