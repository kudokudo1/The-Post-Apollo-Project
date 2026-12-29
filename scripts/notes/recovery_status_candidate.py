"""Status-only Notes recovery observation for the shared Sync seam.

Existing owner and verifier are reused; this is a disposable rehearsal,
not a service, writer, credential client, migration or NAS adapter.
No document content, IDs, hashes, paths, keys or raw error text are returned.
"""
import re
import sqlite3



def _status():
    # Deliberately compatible in spirit/flags with Tasks M13q Recovery.
    # No keyring status is inferred by this owner; Connections remains its
    # sole shared probe. No local integrity proof implies protected authority.
    return {
        "version": 1,
        "owner": "notes",
        "statusOnly": True,
        "localEvidenceOnly": True,
        "sourceStatus": "NOT_INSPECTED",
        "backupStatus": "NOT_INSPECTED",
        "candidateStatus": "NOT_INSPECTED",
        "lineageStatus": "NOT_INSPECTED",
        "branchStatus": "NOT_INSPECTED",
        "compositionStatus": "NOT_INSPECTED",
        "offsiteStatus": "NOT_ENROLLED",
        "keyringStatus": "NOT_INSPECTED_BY_NOTES",
        "realGrantActive": False,
        "keyringUnlocked": False,
        "offsiteBackupVerified": False,
        "liveWriteReady": False,
        "canCapture": False,
        "canDecrypt": False,
        "canPreview": False,
        "canClear": False,
        "canRestore": False,
        "canWriteNotes": False,
    }


def _digest(value):
    return type(value) is str and re.fullmatch(r"[0-9a-f]{64}", value) is not None


def _source_error(json_owner,error):
    # An allowlisted status, not exception text from user files or paths.
    if isinstance(error, json_owner.Rejected):
        return {
            "AUTHORITY_NOT_INITIALIZED": "JSON_AUTHORITY_NOT_INITIALIZED",
            "WRITER_BUSY": "JSON_OWNER_BUSY",
            "JSON_AUTHORITY_LOCKED": "JSON_AUTHORITY_REVIEW_REQUIRED",
            "AUTHORITY_RECOVERY_REQUIRED": "JSON_AUTHORITY_REVIEW_REQUIRED",
            "SOURCE_CHANGED": "SOURCE_CHANGED",
        }.get(str(error), "JSON_SOURCE_REVIEW_REQUIRED")
    return "JSON_SOURCE_REVIEW_REQUIRED"


def _review_json_source(json_owner,root, reviewed_source_sha256, *, validate):
    # Do not retain an owner lock during separate backup/candidate I/O.
    with json_owner.ownership(root, initialize=False):
        raw = json_owner.current(root)
        if json_owner.digest(raw) != reviewed_source_sha256:
            return "SOURCE_CHANGED"
        if raw is None:
            return "JSON_SOURCE_EMPTY"
        if validate:
            # The existing canonical parser and source format, not a
            # second Notes schema or authority marker.
            json_owner.migration.legacy(raw)
        return "JSON_REVIEWED_SOURCE"


def observe_json_recovery(root, reviewed_source_sha256, migration_root=None, *, _owner=None):
    """Observe the exact existing N3g JSON source and optional N3e attempt.

    Caller must supply its already reviewed source digest (or ABSENT) and
    explicit private fixture roots. Acquire the N3g read-only lock path
    without initialization. Never discover a live path or capture, recover,
    freeze, migrate, write, or inspect actual secret/attachment content.
    """
    # The installed JSON CLI imports this fixture through its existing
    # sibling loader under -I. Reuse that exact owner module; no second
    # owner import, discovery, or alternate process in the live seam.
    if _owner is None:
        import json_writer_authority as json_owner
    else:
        json_owner = _owner
    out = _status()
    if not (_digest(reviewed_source_sha256) or reviewed_source_sha256 == "ABSENT"):
        out["sourceStatus"] = "SOURCE_REVIEW_REQUIRED"
        return out
    try:
        out["sourceStatus"] = _review_json_source(json_owner,root, reviewed_source_sha256, validate=True)
        if out["sourceStatus"] != "JSON_REVIEWED_SOURCE" or migration_root is None:
            return out
        # Existing N3e read-only reinspection validates exact backup bytes,
        # receipt and candidate data independently, outside the JSON lock.
        observed = json_owner.migration.inspect(migration_root)
        # An intervening owner edit invalidates the whole observation. This
        # is not an atomic backup or anti-rollback proof; it is exact source
        # readback at both ends of the independent fixture observation.
        latest = _review_json_source(json_owner,root, reviewed_source_sha256, validate=False)
        if latest != "JSON_REVIEWED_SOURCE":
            return {**_status(), "sourceStatus": latest}
        if observed.get("backupVerified") is not True:
            out["backupStatus"] = "LOCAL_BACKUP_UNVERIFIED"
            out["candidateStatus"] = "RECOVERY_REVIEW"
            return out
        if observed.get("status") != "VERIFIED_CANDIDATE":
            # The partial N3e result deliberately has no source digest.
            # Do not silently equate a verified partial backup with our
            # current reviewed source, or infer a reference from its path.
            out["backupStatus"] = "LOCAL_BACKUP_VERIFIED_UNBOUND"
            out["candidateStatus"] = "RECOVERY_REVIEW"
            return out
        if not _digest(observed.get("sourceSha256")):
            out["backupStatus"] = "LOCAL_BACKUP_UNVERIFIED"
            out["candidateStatus"] = "RECOVERY_REVIEW"
            return out
        if observed["sourceSha256"] != reviewed_source_sha256:
            out["backupStatus"] = "LOCAL_BACKUP_STALE"
            out["candidateStatus"] = "VERIFIED_OLDER_CANDIDATE_NOT_ACTIVE"
            return out
        out["backupStatus"] = "LOCAL_BACKUP_MATCHES_REVIEWED_SOURCE"
        out["candidateStatus"] = "VERIFIED_CANDIDATE_NOT_ACTIVE"
        return out
    except (OSError, ValueError, TypeError, KeyError, sqlite3.Error) as error:
        return {**_status(), "sourceStatus": _source_error(json_owner,error)}


def observe_candidate_recovery(con, notebook, reviewed_tip, branch_bytes,
                               reviewed_branch_sha256, *, checkpoint_id=None,
                               reviewed_checkpoint_sha256=None):
    """Observe one detached branch through the actual persistent verifier.

    The connection is an explicit idle query-only disposable SQLite handle,
    never a path or a second owner. Receipts belong to the caller; no implied
    trust root, storage enrollment or claim of an active SQLite notebook.
    A composition checkpoint is separately inspected only if an exact
    reviewed ID and digest are supplied. Observations are not a grant or a
    combined atomic backup manifest.
    """
    # Candidate-only modules never load through the production JSON
    # status request. The mounted seam observes JSON, not SQLite cutover.
    import offline_branch_candidate as branches
    import record_history_candidate as history
    import record_lineage_candidate as lineage
    out = _status()
    try:
        if (not isinstance(con, sqlite3.Connection) or con.in_transaction
                or con.execute("PRAGMA query_only").fetchone() != (1,)):
            out["candidateStatus"] = "QUERY_ONLY_CANDIDATE_REQUIRED"
            return out
        out["candidateStatus"] = "CANDIDATE_NOT_ACTIVE"
        try:
            draft = branches.unpack_branch(branch_bytes, reviewed_sha256=reviewed_branch_sha256)
        except (ValueError, TypeError, KeyError):
            out["branchStatus"] = "BRANCH_RECEIPT_REVIEW_REQUIRED"
            return out
        try:
            plan = lineage.review(con, notebook, draft, reviewed_tip)
        except (OSError, ValueError, TypeError, KeyError, sqlite3.Error):
            out["lineageStatus"] = "LINEAGE_REVIEW_REQUIRED"
            out["branchStatus"] = "BRANCH_HELD"
            return out
        mapping = {
            "REVIEW": "LOCAL_BRANCH_EXPLICIT_REVIEW_REQUIRED",
            "CONFLICT": "LOCAL_BRANCH_CONFLICT_PRESERVED",
            "NO_CHANGE": "LOCAL_BRANCH_ALREADY_CONVERGED",
        }
        if plan.status not in mapping:
            out["lineageStatus"] = "LINEAGE_REVIEW_REQUIRED"
            out["branchStatus"] = "BRANCH_HELD"
            return out
        out["lineageStatus"] = "LOCAL_LINEAGE_VERIFIED"
        out["branchStatus"] = mapping[plan.status]
        if checkpoint_id is not None or reviewed_checkpoint_sha256 is not None:
            if (type(checkpoint_id) is not int or not _digest(reviewed_checkpoint_sha256)):
                out["compositionStatus"] = "COMPOSITION_REVIEW_REQUIRED"
                return out
            try:
                checkpoint = history.read_composition_checkpoint(con, checkpoint_id)
                if checkpoint["manifestSha256"] == reviewed_checkpoint_sha256:
                    out["compositionStatus"] = "LOCAL_COMPOSITION_VERIFIED"
                else:
                    out["compositionStatus"] = "COMPOSITION_REVIEW_REQUIRED"
            except (OSError, ValueError, TypeError, KeyError, sqlite3.Error):
                out["compositionStatus"] = "COMPOSITION_REVIEW_REQUIRED"
        return out
    except (OSError, ValueError, TypeError, KeyError, sqlite3.Error):
        return {**_status(), "candidateStatus": "CANDIDATE_REVIEW_REQUIRED"}
