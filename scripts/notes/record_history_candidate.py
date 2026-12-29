"""Isolated N3 record-history and composition rehearsal.

Uses the existing caller-owned disposable SQLite record candidate. No path,
CLI, QML mount, migration, automatic capture, live admission, or authority
change. The extension is intentionally not a new production schema version.
"""
import hashlib
import json

import record_storage_candidate as records

Rejected = records.Rejected
MAX_REFS = 64
MAX_COMPOSITES = 1_000
MAX_VERSIONS = 100_000
MAX_CHECKPOINTS = 10_000
EXTENSION_VERSION = 1
DDL = (
    "CREATE TABLE history_candidate_meta (id INTEGER PRIMARY KEY CHECK(id=1), version INTEGER NOT NULL, next_composite INTEGER NOT NULL, next_checkpoint INTEGER NOT NULL)",
    "CREATE TABLE history_candidate_bodies (body_hash TEXT PRIMARY KEY, body TEXT NOT NULL)",
    """CREATE TABLE history_candidate_versions (
        note_id TEXT NOT NULL, revision INTEGER NOT NULL,
        title TEXT NOT NULL, metadata TEXT NOT NULL,
        body_hash TEXT NOT NULL REFERENCES history_candidate_bodies(body_hash),
        snapshot_hash TEXT NOT NULL, PRIMARY KEY(note_id,revision))""",
    """CREATE TABLE history_candidate_compositions (
        id TEXT PRIMARY KEY, ordinal INTEGER UNIQUE NOT NULL, title TEXT NOT NULL,
        revision INTEGER NOT NULL)""",
    # A live reference intentionally does not FK the current note row:
    # deletion must become a visible missing source, never erase a reference.
    # A pinned reference must bind an existing immutable version.
    """CREATE TABLE history_candidate_refs (
        composition TEXT NOT NULL REFERENCES history_candidate_compositions(id),
        slot TEXT NOT NULL, position INTEGER NOT NULL, target TEXT NOT NULL,
        pinned_revision INTEGER, PRIMARY KEY(composition,slot), UNIQUE(composition,position),
        FOREIGN KEY(target,pinned_revision) REFERENCES history_candidate_versions(note_id,revision))""",
    "CREATE INDEX history_candidate_backlinks ON history_candidate_refs(target,composition,position)",
    """CREATE TABLE history_candidate_checkpoints (
        id INTEGER PRIMARY KEY, composition TEXT NOT NULL REFERENCES history_candidate_compositions(id),
        manifest TEXT NOT NULL, manifest_hash TEXT NOT NULL, UNIQUE(composition,manifest_hash))""",
    """CREATE TABLE history_candidate_checkpoint_refs (
        checkpoint INTEGER NOT NULL REFERENCES history_candidate_checkpoints(id),
        slot TEXT NOT NULL, target TEXT NOT NULL, revision INTEGER NOT NULL,
        PRIMARY KEY(checkpoint,slot),
        FOREIGN KEY(target,revision) REFERENCES history_candidate_versions(note_id,revision))""",
)

def _json(value):
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"), allow_nan=False)

def _body_hash(body):
    return hashlib.sha256(body.encode("utf-8")).hexdigest()

def initialize(con):
    """Explicit install into an already initialized, disposable candidate."""
    with records.transaction(con, True):
        records.require_schema(con)
        if con.execute("SELECT 1 FROM sqlite_master WHERE name GLOB 'history_candidate_*' LIMIT 1").fetchone():
            raise Rejected("HISTORY_ALREADY_INITIALIZED")
        for ddl in DDL:
            con.execute(ddl)
        con.execute("INSERT INTO history_candidate_meta VALUES(1,?,?,?)",(EXTENSION_VERSION,1,1))
        # Immutable records cannot be modified through this candidate. This is
        # an integrity guard, not protection from untrusted SQL or file access.
        for table in ("bodies","versions","checkpoints","checkpoint_refs"):
            for op in ("UPDATE","DELETE"):
                con.execute(f"""CREATE TRIGGER history_candidate_immutable_{table}_{op.lower()}
                    BEFORE {op} ON history_candidate_{table}
                    BEGIN SELECT RAISE(ABORT,'immutable history'); END""")
    return {"historyCandidateVersion":EXTENSION_VERSION,"writeReady":False}

def _require(con):
    records.require_schema(con)
    if not con.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='history_candidate_meta'").fetchone():
        raise Rejected("HISTORY_NOT_INITIALIZED")
    row=con.execute("SELECT version FROM history_candidate_meta WHERE id=1").fetchone()
    if row != (EXTENSION_VERSION,):
        raise Rejected("UNSUPPORTED_HISTORY")

def _note_identity(note_id,revision=None):
    if not records.identifier(note_id,"n"):
        raise Rejected("UNKNOWN_ID")
    if revision is not None and not records.integer(revision,1,records.MAX_ID):
        raise Rejected("INVALID_REVISION")

def _read_version(con,note_id,revision):
    row=con.execute("""SELECT v.title,v.metadata,v.body_hash,v.snapshot_hash,b.body
        FROM history_candidate_versions v JOIN history_candidate_bodies b ON b.body_hash=v.body_hash
        WHERE v.note_id=? AND v.revision=?""",(note_id,revision)).fetchone()
    if row is None:
        raise Rejected("VERSION_NOT_CAPTURED")
    try:
        meta=json.loads(row[1])
        snapshot={**meta,"body":row[4]}
        valid=(type(meta) is dict and meta.get("id")==note_id and meta.get("revision")==revision
            and meta.get("title")==row[0] and _body_hash(row[4])==row[2]
            and records.digest(snapshot)==row[3])
    except (TypeError, ValueError, UnicodeError):
        valid=False
    if not valid:
        raise Rejected("CHECKPOINT_INTEGRITY_FAILED")
    return {"note":snapshot,"snapshotSha256":row[3],"bodySha256":row[2]}

def _capture_note(con,note_id,expected_revision):
    snapshot=records._note_detail(con,note_id)
    if snapshot is None:
        raise Rejected("UNKNOWN_ID")
    if snapshot["revision"]!=expected_revision:
        raise Rejected("STALE_REVISION")
    sh=records.digest(snapshot)
    bh=_body_hash(snapshot["body"])
    existing=con.execute("SELECT snapshot_hash FROM history_candidate_versions WHERE note_id=? AND revision=?",
                         (note_id,expected_revision)).fetchone()
    if existing is not None:
        old=_read_version(con,note_id,expected_revision)
        if old["snapshotSha256"]!=sh:
            raise Rejected("REVISION_CONTENT_MISMATCH")
        return old
    if con.execute("SELECT count(*) FROM history_candidate_versions").fetchone()[0]>=MAX_VERSIONS:
        raise Rejected("HISTORY_CAPACITY")
    oldbody=con.execute("SELECT body FROM history_candidate_bodies WHERE body_hash=?",(bh,)).fetchone()
    if oldbody is None:
        con.execute("INSERT INTO history_candidate_bodies VALUES(?,?)",(bh,snapshot["body"]))
    elif oldbody[0]!=snapshot["body"]:
        raise Rejected("BODY_HASH_MISMATCH")
    metadata={k:v for k,v in snapshot.items() if k!="body"}
    con.execute("INSERT INTO history_candidate_versions VALUES(?,?,?,?,?,?)",
                (note_id,expected_revision,snapshot["title"],_json(metadata),bh,sh))
    return {"note":snapshot,"snapshotSha256":sh,"bodySha256":bh}

def capture_note_version(con,note_id,expected_revision):
    _note_identity(note_id,expected_revision)
    if expected_revision is None:
        raise Rejected("INVALID_REVISION")
    with records.transaction(con,True):
        _require(con)
        return _capture_note(con,note_id,expected_revision)

def read_note_version(con,note_id,revision):
    _note_identity(note_id,revision)
    if revision is None:
        raise Rejected("INVALID_REVISION")
    with records.transaction(con):
        _require(con)
        return _read_version(con,note_id,revision)

def note_history(con,note_id,after=0,limit=100):
    _note_identity(note_id)
    if not records.integer(after,0,records.MAX_ID) or not records.integer(limit,1,100):
        raise Rejected("INVALID_PAGE")
    with records.transaction(con):
        _require(con)
        rows=con.execute("""SELECT revision,title,snapshot_hash FROM history_candidate_versions
            WHERE note_id=? AND revision>? ORDER BY revision LIMIT ?""",(note_id,after,limit+1)).fetchall()
        return {"items":[{"noteId":note_id,"revision":r,"title":t,"snapshotSha256":h}
                         for r,t,h in rows[:limit]],
                "nextAfter":rows[limit-1][0] if len(rows)>limit else None}

def create_composition(con,title):
    if not records.text_ok(title,120):
        raise Rejected("INVALID_COMPOSITION")
    with records.transaction(con,True):
        _require(con)
        n=con.execute("SELECT next_composite FROM history_candidate_meta WHERE id=1").fetchone()[0]
        if not records.integer(n,1,MAX_COMPOSITES):
            raise Rejected("COMPOSITION_CAPACITY")
        ident="c"+str(n)
        con.execute("INSERT INTO history_candidate_compositions VALUES(?,?,?,1)",(ident,n,title))
        con.execute("UPDATE history_candidate_meta SET next_composite=? WHERE id=1",(n+1,))
        return {"id":ident,"revision":1,"title":title}

def _composition(con,ident,expected=None):
    if not records.identifier(ident,"c"):
        raise Rejected("UNKNOWN_COMPOSITION")
    row=con.execute("SELECT title,revision FROM history_candidate_compositions WHERE id=?",(ident,)).fetchone()
    if row is None:
        raise Rejected("UNKNOWN_COMPOSITION")
    if expected is not None and (not records.integer(expected,1,records.MAX_ID) or row[1]!=expected):
        raise Rejected("STALE_COMPOSITION_REVISION")
    return {"id":ident,"title":row[0],"revision":row[1]}

def _refs(con,ident):
    return [{"slotId":slot,"noteId":target,"pinnedRevision":pin}
            for slot,target,pin in con.execute("""SELECT slot,target,pinned_revision
                FROM history_candidate_refs WHERE composition=? ORDER BY position""",(ident,))]

def replace_references(con,ident,expected_revision,references):
    if not records.integer(expected_revision,1,records.MAX_ID):
        raise Rejected("INVALID_REVISION")
    if type(references) is not list or len(references)>MAX_REFS:
        raise Rejected("REFERENCE_CAPACITY")
    slots=set()
    for ref in references:
        if (type(ref) is not dict or set(ref)!={"slotId","noteId","pinnedRevision"}
                or not records.identifier(ref["slotId"],"r") or ref["slotId"] in slots):
            raise Rejected("INVALID_REFERENCE")
        _note_identity(ref["noteId"],ref["pinnedRevision"])
        slots.add(ref["slotId"])
    with records.transaction(con,True):
        _require(con)
        _composition(con,ident,expected_revision)
        old=_refs(con,ident)
        if old==references:
            raise Rejected("NO_CHANGE")
        if expected_revision>=records.MAX_ID:
            raise Rejected("REVISION_EXHAUSTED")
        # Existing missing references may remain/reorder/remove; a new live
        # reference cannot be manufactured to a nonexistent note.
        for ref in references:
            pin=ref["pinnedRevision"]
            if pin is None:
                if (ref not in old and not con.execute("SELECT 1 FROM notes WHERE id=?",(ref["noteId"],)).fetchone()):
                    raise Rejected("UNKNOWN_LINK_TARGET")
            else:
                _read_version(con,ref["noteId"],pin)
        con.execute("DELETE FROM history_candidate_refs WHERE composition=?",(ident,))
        con.executemany("INSERT INTO history_candidate_refs VALUES(?,?,?,?,?)",
                        [(ident,r["slotId"],i,r["noteId"],r["pinnedRevision"]) for i,r in enumerate(references)])
        con.execute("UPDATE history_candidate_compositions SET revision=revision+1 WHERE id=?",(ident,))
        return _composition(con,ident)

def _resolve(con,ident):
    out=[]
    for ref in _refs(con,ident):
        pin=ref["pinnedRevision"]
        if pin is None:
            row=con.execute("SELECT title,revision FROM notes WHERE id=?",(ref["noteId"],)).fetchone()
        else:
            row=con.execute("SELECT title,revision FROM history_candidate_versions WHERE note_id=? AND revision=?",
                            (ref["noteId"],pin)).fetchone()
        out.append({**ref,"state":"MISSING" if row is None else "AVAILABLE",
                    "title":row[0] if row else None,"resolvedRevision":row[1] if row else None})
    return out

def resolve_composition(con,ident):
    """Metadata only. A missing source is not dropped or replaced."""
    with records.transaction(con):
        _require(con)
        return {**_composition(con,ident),"references":_resolve(con,ident)}

def backlinks(con,note_id,after=0,limit=100):
    _note_identity(note_id)
    if not records.integer(after,0,MAX_COMPOSITES) or not records.integer(limit,1,100):
        raise Rejected("INVALID_PAGE")
    with records.transaction(con):
        _require(con)
        # Cursor counts compositions, not individual slots; all matching slots
        # of a given composition are included together.
        rows=con.execute("""SELECT c.id,c.ordinal,c.title,c.revision FROM history_candidate_compositions c
            WHERE c.ordinal>? AND EXISTS(SELECT 1 FROM history_candidate_refs r WHERE r.composition=c.id AND r.target=?)
            ORDER BY c.ordinal LIMIT ?""",(after,note_id,limit+1)).fetchall()
        return {"items":[{"id":i,"title":t,"revision":rev,
                           "references":[r for r in _refs(con,i) if r["noteId"]==note_id]}
                          for i,o,t,rev in rows[:limit]],
                "nextAfter":rows[limit-1][1] if len(rows)>limit else None}

def capture_composition(con,ident,expected_revision,expected_sources):
    """Checkpoint one exact reviewed composition and all its source versions.

    expected_sources maps every slotId to its reviewed resolved note revision.
    Layout/placement is deliberately absent until the presentation owner
    chooses representation. No partial writes on a missing or stale source.
    """
    if not records.integer(expected_revision,1,records.MAX_ID):
        raise Rejected("INVALID_REVISION")
    if type(expected_sources) is not dict or len(expected_sources)>MAX_REFS or any(
        not records.identifier(k,"r") or not records.integer(v,1,records.MAX_ID)
        for k,v in expected_sources.items()):
        raise Rejected("INVALID_SOURCE_REVISIONS")
    with records.transaction(con,True):
        _require(con)
        comp=_composition(con,ident,expected_revision)
        refs=_resolve(con,ident)
        if any(r["state"]!="AVAILABLE" for r in refs):
            raise Rejected("MISSING_SOURCE")
        if {r["slotId"]:r["resolvedRevision"] for r in refs}!=expected_sources:
            raise Rejected("STALE_SOURCE_REVISIONS")
        exact=[]
        for ref in refs:
            n,r=ref["noteId"],ref["resolvedRevision"]
            cp=_capture_note(con,n,r) if ref["pinnedRevision"] is None else _read_version(con,n,r)
            exact.append({"slotId":ref["slotId"],"noteId":n,"revision":r,
                          "pinnedRevision":ref["pinnedRevision"],"snapshotSha256":cp["snapshotSha256"]})
        manifest={**comp,"references":exact}
        sha=records.digest(manifest)
        old=con.execute("SELECT id,manifest FROM history_candidate_checkpoints WHERE composition=? AND manifest_hash=?",
                        (ident,sha)).fetchone()
        if old:
            if json.loads(old[1])!=manifest:
                raise Rejected("CHECKPOINT_INTEGRITY_FAILED")
            return {"checkpointId":old[0],"manifest":manifest,"manifestSha256":sha}
        cid=con.execute("SELECT next_checkpoint FROM history_candidate_meta WHERE id=1").fetchone()[0]
        if not records.integer(cid,1,MAX_CHECKPOINTS):
            raise Rejected("CHECKPOINT_CAPACITY")
        con.execute("INSERT INTO history_candidate_checkpoints VALUES(?,?,?,?)",(cid,ident,_json(manifest),sha))
        con.executemany("INSERT INTO history_candidate_checkpoint_refs VALUES(?,?,?,?)",
                       [(cid,r["slotId"],r["noteId"],r["revision"]) for r in exact])
        con.execute("UPDATE history_candidate_meta SET next_checkpoint=? WHERE id=1",(cid+1,))
        return {"checkpointId":cid,"manifest":manifest,"manifestSha256":sha}

def read_composition_checkpoint(con,checkpoint_id):
    if not records.integer(checkpoint_id,1,MAX_CHECKPOINTS):
        raise Rejected("UNKNOWN_CHECKPOINT")
    with records.transaction(con):
        _require(con)
        row=con.execute("SELECT composition,manifest,manifest_hash FROM history_candidate_checkpoints WHERE id=?",
                        (checkpoint_id,)).fetchone()
        if row is None:
            raise Rejected("UNKNOWN_CHECKPOINT")
        try:
            manifest=json.loads(row[1])
            expected={(r["slotId"],r["noteId"],r["revision"]) for r in manifest["references"]}
            actual=set(con.execute("SELECT slot,target,revision FROM history_candidate_checkpoint_refs WHERE checkpoint=?",
                                   (checkpoint_id,)))
            if manifest["id"]!=row[0] or records.digest(manifest)!=row[2] or expected!=actual:
                raise ValueError
            for r in manifest["references"]:
                cp=_read_version(con,r["noteId"],r["revision"])
                if cp["snapshotSha256"]!=r["snapshotSha256"]:
                    raise ValueError
        except (TypeError, ValueError, KeyError, UnicodeError):
            raise Rejected("CHECKPOINT_INTEGRITY_FAILED") from None
        return {"checkpointId":checkpoint_id,"manifest":manifest,"manifestSha256":row[2]}
