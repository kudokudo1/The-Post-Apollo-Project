"""Joint Notes history/branch rehearsal on the existing disposable owner.

No storage path, new writer, runtime API, automatic retry or trust grant.
Notebook scope and lineage observations remain externally verified inputs.
History snapshots authenticate neither notebook identity nor ancestry.
"""
import offline_branch_candidate as branch
import record_history_candidate as history
import record_storage_candidate as records


def _projection(notebook, note):
    return branch.Projection(notebook, note["id"], note["revision"],
                             records.digest(note), note["title"], note["body"])


def _plan(con, notebook, draft, ancestry):
    history._require(con)
    if type(draft) is not branch.Branch:
        raise branch.Rejected("BRANCH_REQUIRED")
    # Never resolve a foreign-namespace branch by a coincidentally equal n#.
    if draft.base.notebook != notebook:
        return branch.Reconciliation("HOLD", "DOCUMENT_IDENTITY_MISMATCH",
                                     draft, None, (), None)
    try:
        snapshot = history._read_version(con, draft.base.note_id, draft.base.revision)
    except records.Rejected as exc:
        if str(exc) != "VERSION_NOT_CAPTURED":
            raise
        verified_base = None
    else:
        verified_base = _projection(notebook, snapshot["note"])
    current = records._note_detail(con, draft.base.note_id)
    if current is not None:
        current = _projection(notebook, current)
    return branch.plan_reconciliation(draft, current, verified_base=verified_base,
                                      ancestry=ancestry)


def review(con, notebook, draft, *, ancestry=None):
    """Read-only review using an exact, integrity-checked historical base."""
    with records.transaction(con):
        return _plan(con, notebook, draft, ancestry)


def apply_review(con, notebook, draft, reviewed, now, *, ancestry=None):
    """Explicit synthetic owner admission. Exact review is rechecked under lock.

    Existing owner edit mechanics and pre/post checkpoints share one transaction.
    No composition or detached branch is modified; the caller retains the draft.
    External scope and ancestry remain the caller's verified observations.
    """
    if type(reviewed) is not branch.Reconciliation or reviewed.status != "REVIEW":
        raise branch.Rejected("REVIEW_REQUIRED")
    with records.transaction(con, True):
        fresh = _plan(con, notebook, draft, ancestry)
        if fresh != reviewed:
            raise branch.Rejected("REVIEW_CHANGED")
        current = fresh.current
        before = history._capture_note(con, current.note_id, current.revision)
        result = records._edit_note(con, current.note_id, current.revision,
                                    *fresh.proposed_content, now)
        after = history._capture_note(con, result["id"], result["revision"])
        return {"noteId": result["id"], "revision": result["revision"],
                "previousSnapshotSha256": before["snapshotSha256"],
                "snapshotSha256": after["snapshotSha256"],
                "branchSha256": draft.sha256}
