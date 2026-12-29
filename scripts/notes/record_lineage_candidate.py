"""Bounded lineage rehearsal for the existing disposable Notes record owner.

A trusted fixture caller retains the latest tip separately. This is integrity
evidence, not authority, authentication, managed custody, or a production
migration. Only explicitly witnessed owner title/body edits are in this chain.
Unenrolled operations leave a gap; the verifier must never manufacture ancestry.
"""
from dataclasses import dataclass
import offline_branch_candidate as branch
import record_history_candidate as history
import record_storage_candidate as records
import record_branch_integration_candidate as joint

MAX_CHAIN = 256


@dataclass(frozen=True)
class Tip:
    notebook: str
    note_id: str
    revision: int
    sha256: str


def initialize(con, notebook):
    if not branch._opaque(notebook):
        raise branch.Rejected("INVALID_NOTEBOOK_SCOPE")
    with records.transaction(con, True):
        history._require(con)
        if con.execute("SELECT 1 FROM sqlite_master WHERE name GLOB 'lineage_candidate_*' LIMIT 1").fetchone():
            raise records.Rejected("LINEAGE_ALREADY_INITIALIZED")
        con.execute("""CREATE TABLE lineage_candidate_scope (
            id INTEGER PRIMARY KEY CHECK(id=1), notebook TEXT NOT NULL)""")
        con.execute("INSERT INTO lineage_candidate_scope VALUES(1,?)",(notebook,))
        con.execute("""CREATE TABLE lineage_candidate_edges (
            note_id TEXT NOT NULL, revision INTEGER NOT NULL, parent_sha TEXT,
            snapshot_sha TEXT NOT NULL, chain_sha TEXT NOT NULL,
            PRIMARY KEY(note_id,revision),
            FOREIGN KEY(note_id,revision) REFERENCES history_candidate_versions(note_id,revision))""")
        for table in ("scope","edges"):
            for op in ("UPDATE","DELETE"):
                con.execute(f"""CREATE TRIGGER lineage_candidate_immutable_{table}_{op.lower()}
                    BEFORE {op} ON lineage_candidate_{table}
                    BEGIN SELECT RAISE(ABORT,'immutable lineage'); END""")


def _scope(con, notebook):
    history._require(con)
    if not con.execute("SELECT 1 FROM sqlite_master WHERE type='table' AND name='lineage_candidate_scope'").fetchone():
        raise records.Rejected("LINEAGE_NOT_INITIALIZED")
    row=con.execute("SELECT notebook FROM lineage_candidate_scope WHERE id=1").fetchone()
    if not branch._opaque(notebook) or row != (notebook,):
        raise records.Rejected("NOTEBOOK_SCOPE_MISMATCH")


def _edge_hash(notebook,note_id,revision,parent,snapshot):
    return records.digest({"kind":"notes-lineage-edge-v1","notebook":notebook,
                           "noteId":note_id,"revision":revision,"parentSha256":parent,
                           "snapshotSha256":snapshot})


def _append(con, notebook, snapshot, parent):
    note=snapshot["note"]
    ident,revision=note["id"],note["revision"]
    parent_sha=None if parent is None else parent.sha256
    sha=_edge_hash(notebook,ident,revision,parent_sha,snapshot["snapshotSha256"])
    con.execute("INSERT INTO lineage_candidate_edges VALUES(?,?,?,?,?)",
                (ident,revision,parent_sha,snapshot["snapshotSha256"],sha))
    return Tip(notebook,ident,revision,sha)


def enroll(con, notebook, note_id, expected_revision):
    """Explicit baseline; earlier revisions are not thereby proved."""
    history._note_identity(note_id,expected_revision)
    if expected_revision is None:
        raise records.Rejected("INVALID_REVISION")
    with records.transaction(con,True):
        _scope(con,notebook)
        if con.execute("SELECT 1 FROM lineage_candidate_edges WHERE note_id=?",(note_id,)).fetchone():
            raise records.Rejected("LINEAGE_ALREADY_ENROLLED")
        snapshot=history._capture_note(con,note_id,expected_revision)
        return _append(con,notebook,snapshot,None)


def _verified(con, notebook, tip):
    _scope(con,notebook)
    if (type(tip) is not Tip or tip.notebook != notebook or
            not branch._note_id(tip.note_id) or
            not branch._integer(tip.revision,1,branch.MAX_REVISION) or
            not branch._digest(tip.sha256)):
        raise records.Rejected("REVIEWED_TIP_REQUIRED")
    rows=con.execute("""SELECT revision,parent_sha,snapshot_sha,chain_sha
        FROM lineage_candidate_edges WHERE note_id=? ORDER BY revision LIMIT ?""",
        (tip.note_id,MAX_CHAIN+1)).fetchall()
    if not rows:
        raise records.Rejected("LINEAGE_NOT_ENROLLED")
    if len(rows)>MAX_CHAIN:
        raise records.Rejected("LINEAGE_CAPACITY")
    # A self-consistent but older restored database is insufficient. Require
    # exact independently retained tip and current source projection.
    if (rows[-1][0],rows[-1][3]) != (tip.revision,tip.sha256):
        raise records.Rejected("REVIEWED_TIP_MISMATCH")
    snapshots={}
    last_revision=None
    parent=None
    for revision,parent_sha,snapshot_sha,chain_sha in rows:
        if parent_sha!=parent or (last_revision is not None and revision!=last_revision+1):
            raise records.Rejected("LINEAGE_GAP")
        snapshot=history._read_version(con,tip.note_id,revision)
        if (snapshot["snapshotSha256"]!=snapshot_sha or
                chain_sha!=_edge_hash(notebook,tip.note_id,revision,parent_sha,snapshot_sha)):
            raise records.Rejected("LINEAGE_INTEGRITY_FAILED")
        snapshots[revision]=snapshot["note"]
        last_revision=revision
        parent=chain_sha
    live=records._note_detail(con,tip.note_id)
    if live is None:
        raise records.Rejected("CURRENT_DOCUMENT_UNAVAILABLE")
    if records.digest(live)!=records.digest(snapshots[tip.revision]):
        raise records.Rejected("UNWITNESSED_OWNER_CHANGE")
    return snapshots


def _change(con, notebook, tip, verified, title, body, now):
    if len(verified)>=MAX_CHAIN:
        raise records.Rejected("LINEAGE_CAPACITY")
    result=records._edit_note(con,tip.note_id,tip.revision,title,body,now)
    snapshot=history._capture_note(con,result["id"],result["revision"])
    return _append(con,notebook,snapshot,tip)


def owner_edit(con, notebook, reviewed_tip, title, body, now):
    """Existing owner guarded title/body edit plus its observed transition."""
    with records.transaction(con,True):
        verified=_verified(con,notebook,reviewed_tip)
        return _change(con,notebook,reviewed_tip,verified,title,body,now)


def _review(con, notebook, draft, tip, verified):
    if type(draft) is not branch.Branch:
        raise branch.Rejected("BRANCH_REQUIRED")
    if draft.base.identity != (notebook,tip.note_id):
        return branch.Reconciliation("HOLD","DOCUMENT_IDENTITY_MISMATCH",draft,None,(),None)
    base=verified.get(draft.base.revision)
    current=joint._projection(notebook,verified[tip.revision])
    if base is None:
        return branch.Reconciliation("HOLD","BASE_NOT_IN_LINEAGE",draft,current,(),None)
    base=joint._projection(notebook,base)
    if base != draft.base:
        return branch.Reconciliation("HOLD","BASE_NOT_VERIFIED",draft,current,(),None)
    ancestry=branch.OwnerAncestryEvidence(base.sha256,current.sha256)
    return branch.plan_reconciliation(draft,current,verified_base=base,ancestry=ancestry)


def review(con, notebook, draft, reviewed_tip):
    """Read-only proof: no ancestry is inferred from numeric revision order."""
    with records.transaction(con):
        verified=_verified(con,notebook,reviewed_tip)
        return _review(con,notebook,draft,reviewed_tip,verified)


def apply_review(con, notebook, draft, reviewed_tip, reviewed, now):
    """Only an exact explicit prior review can advance the existing owner."""
    if type(reviewed) is not branch.Reconciliation or reviewed.status!="REVIEW":
        raise branch.Rejected("REVIEW_REQUIRED")
    with records.transaction(con,True):
        verified=_verified(con,notebook,reviewed_tip)
        fresh=_review(con,notebook,draft,reviewed_tip,verified)
        if fresh!=reviewed:
            raise branch.Rejected("REVIEW_CHANGED")
        return _change(con,notebook,reviewed_tip,verified,*fresh.proposed_content,now)
