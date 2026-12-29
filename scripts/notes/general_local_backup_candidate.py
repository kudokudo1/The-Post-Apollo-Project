"""Limited general PC-local Notes capture, explicit disposable rehearsal only.

The existing N3g Notes owner is canonical. No CLI/mounted route, migration,
remote adapter, live path discovery, credentials, restore, capture of the
SQLite candidate, retention/deletion or alternate writer. A deliberately
limited snapshot covers current JSON source, owner marker and exact assets.
"""
import base64
from dataclasses import dataclass
import json
from pathlib import Path
import re

import json_writer_authority as owner
import activation_backup_status_candidate as activation
import recovery_status_candidate as recovery

m = owner.migration
Rejected = owner.Rejected
OWNER_DIRECTORY = "owner"
PC_DIRECTORY = "pc-backups"
RECEIPTS = "notes-backup-receipts-candidate-v1"
NOTEBOOK_IDENTITY = "notes-backup-notebook-candidate-v1.json"
SNAPSHOT = "snapshot.json"
MAX_RECEIPT = 8192
SCOPE = "JSON_SOURCE_AND_ASSETS_ONLY"


@dataclass(frozen=True)
class Review:
    source_sha256: str
    snapshot_sha256: str
    snapshot_bytes: int
    asset_manifest_sha256: str
    marker_sha256: str


def _json(value):
    return (json.dumps(value, sort_keys=True, separators=(",", ":")) + "\n").encode("ascii")


def _workspace(workspace):
    # Fixed fixture roles, never discover the production Notes path or take
    # a raw filename/mount from a caller. No implicit directory creation.
    root = m.directory(workspace)
    return root, m.directory(root / OWNER_DIRECTORY)


def _generation(value):
    if type(value) is not str or re.fullmatch(r"g-[0-9a-f]{32}", value) is None:
        raise Rejected("BACKUP_GENERATION_REQUIRED")
    return value


def _notebook(value):
    if type(value) is not str or re.fullmatch(r"nb-[0-9a-f]{32}", value) is None:
        raise Rejected("BACKUP_NOTEBOOK_REQUIRED")
    return value


def _notebook_bytes(notebook):
    return _json({"version": 1, "owner": "notes", "notebook": _notebook(notebook)})


def enroll_notebook(workspace, reviewed_source_sha256, notebook):
    """Explicit immutable disposable notebook identity, not authentication."""
    expected = _notebook_bytes(notebook)
    if not activation._source_hash(reviewed_source_sha256):
        raise Rejected("SOURCE_REVIEW_REQUIRED")
    _, root = _workspace(workspace)
    with owner.ownership(root, initialize=False) as marker:
        _read_review(root, reviewed_source_sha256, marker)
        if owner.exists(root / NOTEBOOK_IDENTITY):
            raise Rejected("BACKUP_NOTEBOOK_ALREADY_ENROLLED")
        owner.atomic(root, NOTEBOOK_IDENTITY, expected, expected=None)
    return owner.digest(expected)


def _require_notebook_locked(root, notebook):
    actual = owner.read_file(root / NOTEBOOK_IDENTITY, MAX_RECEIPT, private=True)
    if notebook is None:
        if actual is not None:
            raise Rejected("BACKUP_NOTEBOOK_REQUIRED")
        return None
    expected = _notebook_bytes(notebook)
    if actual != expected:
        raise Rejected("BACKUP_NOTEBOOK_MISMATCH")
    return owner.digest(actual)


def _identity(snapshot):
    data = m.decode(snapshot)
    marker = activation._exact_b64(data["owner"], 4096)
    if marker not in (owner.JSON_OWNER, owner.STRICT_OWNER) or _json(data) != snapshot:
        raise Rejected("BACKUP_SNAPSHOT_INVALID")
    # Reuse the existing strict exact source/asset/reference validator.
    # It expects the activation artifact's legacy marker. General capture
    # preserves the actual marker; normalize a transient in-memory copy
    # only for the shared validator, never rewrite stored snapshot bytes.
    compatible = _json({**data, "owner": base64.b64encode(owner.JSON_OWNER).decode("ascii")})
    activation._verify_receipt_bytes(
        compatible, {"sourceHash": data["sourceHash"],
                     "backupHash": owner.digest(compatible), "backupBytes": len(compatible)})
    return Review(data["sourceHash"], owner.digest(snapshot), len(snapshot),
                  owner.digest(_json(data["assets"])), owner.digest(marker))


def _read_review(owner_root, expected, marker):
    raw = owner.current(owner_root)
    if owner.digest(raw) != expected:
        raise Rejected("SOURCE_CHANGED")
    with owner.attachment_errors():
        snapshot = owner.activation_snapshot_locked(owner_root, raw, marker)
    return snapshot, _identity(snapshot)


def review(workspace, reviewed_source_sha256):
    """Read-only exact current source, marker and asset inventory review."""
    if not activation._source_hash(reviewed_source_sha256):
        raise Rejected("SOURCE_REVIEW_REQUIRED")
    _, root = _workspace(workspace)
    with owner.ownership(root, initialize=False) as marker:
        _, reviewed = _read_review(root, reviewed_source_sha256, marker)
        return reviewed


def _valid_review(reviewed):
    return (type(reviewed) is Review and activation._source_hash(reviewed.source_sha256)
            and recovery._digest(reviewed.snapshot_sha256)
            and type(reviewed.snapshot_bytes) is int
            and 0 < reviewed.snapshot_bytes <= owner.MAX_ACTIVATION_BACKUP
            and recovery._digest(reviewed.asset_manifest_sha256)
            and reviewed.marker_sha256 in (owner.digest(owner.JSON_OWNER),
                                            owner.digest(owner.STRICT_OWNER)))


def _receipt(generation, reviewed, notebook=None):
    _generation(generation)
    if not _valid_review(reviewed):
        raise Rejected("BACKUP_REVIEW_REQUIRED")
    # The exact receipt can be derived before capturing and retained by
    # the caller to resolve uncertain completion after a crash.
    result = {"version": 1, "owner": "notes", "destination": "pc-local",
            "scope": SCOPE, "generation": generation,
            "sourceSha256": reviewed.source_sha256,
            "snapshotSha256": reviewed.snapshot_sha256,
            "snapshotBytes": reviewed.snapshot_bytes,
            "assetManifestSha256": reviewed.asset_manifest_sha256,
            "markerSha256": reviewed.marker_sha256}
    if notebook is not None:
        result.update(version=2, notebook=_notebook(notebook),
                      notebookIdentitySha256=owner.digest(_notebook_bytes(notebook)))
    return result


def expected_receipt_sha256(generation, reviewed, *, notebook=None):
    return owner.digest(_json(_receipt(generation, reviewed, notebook)))


def capture(workspace, generation, reviewed, *, notebook=None, checkpoint=lambda phase: None):
    """Explicit capture, one attempt only; committed owner receipt is last.

    Work stays under the existing Notes lock (bounded local IO only). The
    distinct PC artifact must be fsynced and independently reopened before
    atomic owner receipt publication. Failed/incomplete artifacts are
    retained; no resume, repair, cleanup, retry or overwrite.
    """
    receipt = _receipt(generation, reviewed, notebook)
    expected = expected_receipt_sha256(generation, reviewed, notebook=notebook)
    workspace, root = _workspace(workspace)
    pc = m.directory(workspace / PC_DIRECTORY)
    with owner.ownership(root, initialize=False) as marker:
        _require_notebook_locked(root, notebook)
        snapshot, fresh = _read_review(root, reviewed.source_sha256, marker)
        if fresh != reviewed:
            raise Rejected("BACKUP_REVIEW_CHANGED")
        registry = root / RECEIPTS
        if not owner.exists(registry):
            registry.mkdir(mode=0o700)
            m.sync_dir(root)
        registry = m.directory(registry)
        receipt_name = generation + ".json"
        attempt = pc / generation
        if owner.exists(registry / receipt_name) or owner.exists(attempt):
            raise Rejected("BACKUP_GENERATION_ALREADY_EXISTS")
        attempt.mkdir(mode=0o700)
        m.sync_dir(pc)
        checkpoint("ATTEMPT_CREATED")
        m.exclusive(attempt / SNAPSHOT, snapshot)
        checkpoint("ARTIFACT_DURABLE")
        independent = m.read_private(attempt / SNAPSHOT, owner.MAX_ACTIVATION_BACKUP)
        if _identity(independent) != reviewed:
            raise Rejected("BACKUP_READBACK_MISMATCH")
        checkpoint("READBACK_VERIFIED")
        # Recheck after fixture injection and before publishing. Existing
        # owner lock protects the source; the target is still checked.
        if (m.read_private(attempt / SNAPSHOT, owner.MAX_ACTIVATION_BACKUP) != independent
                or set(p.name for p in attempt.iterdir()) != {SNAPSHOT}):
            raise Rejected("BACKUP_READBACK_MISMATCH")
        # The existing owner atomic primitive uses exclusive temp, fsync,
        # absent preimage check, rename and fsync under the same owner lock.
        # Only this receipt makes the generation committed.
        owner.atomic(registry, receipt_name, _json(receipt), expected=None)
        checkpoint("RECEIPT_COMMITTED")
        return expected


def _parse_receipt(raw, generation, expected, notebook=None):
    if owner.digest(raw) != expected:
        raise Rejected("BACKUP_RECEIPT_CHANGED")
    data = m.decode(raw)
    r = Review(data["sourceSha256"], data["snapshotSha256"], data["snapshotBytes"],
               data["assetManifestSha256"], data["markerSha256"])
    if _json(_receipt(generation, r, notebook)) != raw:
        raise Rejected("BACKUP_RECEIPT_INVALID")
    return r


def inspect(workspace, generation, reviewed_receipt_sha256, *, notebook=None):
    """Explicit restart status, exact owner receipt plus independent PC bytes.

    The caller retains the expected receipt digest, separate from PC bytes.
    No path lookup, scanning, fallback, source overwrite, or claim of backup
    authenticity/complete history. Committed generations can be historical.
    """
    out = {**recovery._status(), "backupScope": SCOPE,
           "completeNotebookBackup": False, "pcLocalStatus": "NOT_INSPECTED"}
    try:
        _generation(generation)
        if not recovery._digest(reviewed_receipt_sha256):
            raise Rejected("BACKUP_RECEIPT_REVIEW_REQUIRED")
    except ValueError:
        return {**out, "pcLocalStatus": "RECEIPT_REVIEW_REQUIRED"}
    try:
        workspace, root = _workspace(workspace)
        with owner.ownership(root, initialize=False):
            if notebook is not None:
                _require_notebook_locked(root, notebook)
            registry = root / RECEIPTS
            if not owner.exists(registry):
                return {**out, "pcLocalStatus": "NOT_COMMITTED"}
            registry = m.directory(registry)
            raw = owner.read_file(registry / (generation + ".json"), MAX_RECEIPT, private=True)
            if raw is None:
                return {**out, "pcLocalStatus": "NOT_COMMITTED"}
            reviewed = _parse_receipt(raw, generation, reviewed_receipt_sha256, notebook)
        # No owner lock during independent backup inspection. The receipt is
        # immutable in this candidate and exact digest is rechecked below.
        pc = m.directory(workspace / PC_DIRECTORY)
        attempt = m.directory(pc / generation)
        if set(p.name for p in attempt.iterdir()) != {SNAPSHOT}:
            raise Rejected("BACKUP_ARTIFACT_SET_CHANGED")
        independent = m.read_private(attempt / SNAPSHOT, owner.MAX_ACTIVATION_BACKUP)
        if _identity(independent) != reviewed:
            raise Rejected("BACKUP_READBACK_MISMATCH")
        with owner.ownership(root, initialize=False) as marker:
            if notebook is not None:
                _require_notebook_locked(root, notebook)
            if owner.read_file(registry / (generation + ".json"), MAX_RECEIPT, private=True) != raw:
                raise Rejected("BACKUP_RECEIPT_CHANGED")
            # Compare current scope only when safely readable. A historical
            # generation remains verified regardless of current owner edits
            # or a malformed current source. It does not authorize recovery.
            try:
                current = owner.current(root)
                if current is not None:
                    owner.migration.legacy(current)
                if owner.digest(current) != reviewed.source_sha256:
                    source = "HISTORICAL_SOURCE"
                else:
                    _, fresh = _read_review(root, reviewed.source_sha256, marker)
                    source = "CURRENT_SOURCE_ASSETS_MATCH" if fresh == reviewed else "CURRENT_SCOPE_CHANGED"
            except (OSError, ValueError, TypeError, KeyError):
                source = "CURRENT_SCOPE_REVIEW_REQUIRED"
        return {**out, "sourceStatus": source,
                "backupStatus": "LOCAL_REVIEWED_GENERATION",
                "pcLocalStatus": "COMMITTED_EXACT_READBACK"}
    except (OSError, ValueError, TypeError, KeyError, UnicodeError, RecursionError):
        return {**out, "pcLocalStatus": "REVIEW_REQUIRED"}
