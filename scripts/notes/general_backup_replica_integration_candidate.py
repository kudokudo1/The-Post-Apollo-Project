"""Bridge committed general Notes capture to independent replica plan, fixture only.

No live path discovery or runtime integration. The same canonical local
Notes owner holds its immutable fixture identity, capture receipt and plan
receipt; PC and simulated NAS are independently reviewed backup replicas.
"""
import general_local_backup_candidate as capture
import backup_replica_plan_candidate as replicas
import json_writer_authority as owner
import recovery_status_candidate as recovery

m = owner.migration
Rejected = owner.Rejected
SUFFIX = ".replica-plan.json"


def _build(notebook, generation, reviewed_capture_sha256, reviewed, destinations):
    if (not capture._valid_review(reviewed) or
            not recovery._digest(reviewed_capture_sha256)):
        raise Rejected("BACKUP_RECEIPT_REVIEW_REQUIRED")
    capture._notebook(notebook)
    capture._generation(generation)
    if capture.expected_receipt_sha256(generation, reviewed, notebook=notebook) != reviewed_capture_sha256:
        raise Rejected("BACKUP_RECEIPT_MISMATCH")
    identity = owner.digest(capture._notebook_bytes(notebook))
    artifact = replicas.Artifact(capture.SNAPSHOT, reviewed.snapshot_sha256,
                                 reviewed.snapshot_bytes)
    plan = replicas.Plan(2, destinations, reviewed.source_sha256,
                         reviewed.asset_manifest_sha256, (), (artifact,),
                         (notebook, generation, reviewed_capture_sha256,
                          reviewed.marker_sha256, identity))
    if not replicas._valid(plan):
        raise Rejected("BACKUP_DESTINATION_SELECTION_REQUIRED")
    return plan


def _plan_receipt(plan):
    notebook, generation, capture_sha, marker_sha, identity = plan.generation_scope
    return {"version": 2, "owner": "notes", "notebook": notebook,
            "notebookIdentitySha256": identity, "generation": generation,
            "captureReceiptSha256": capture_sha, "markerSha256": marker_sha,
            "destinations": plan.destinations, "planSha256": plan.plan_sha256,
            "scope": capture.SCOPE}


def expected_plan_receipt_sha256(notebook, generation, reviewed_capture_sha256,
                                 reviewed, destinations):
    plan = _build(notebook, generation, reviewed_capture_sha256, reviewed, destinations)
    return owner.digest(capture._json(_plan_receipt(plan)))


def _registry_locked(root, notebook):
    capture._require_notebook_locked(root, notebook)
    return m.directory(root / capture.RECEIPTS)


def _capture_locked(registry, notebook, generation, reviewed_capture_sha256):
    raw = owner.read_file(registry / (generation + ".json"), capture.MAX_RECEIPT,
                          private=True)
    if raw is None:
        raise Rejected("BACKUP_NOT_COMMITTED")
    return capture._parse_receipt(raw, generation, reviewed_capture_sha256, notebook)


def _pc_exact(workspace, generation, reviewed):
    pc = m.directory(workspace / capture.PC_DIRECTORY)
    attempt = m.directory(pc / generation)
    if set(p.name for p in attempt.iterdir()) != {capture.SNAPSHOT}:
        raise Rejected("BACKUP_ARTIFACT_SET_CHANGED")
    raw = m.read_private(attempt / capture.SNAPSHOT, owner.MAX_ACTIVATION_BACKUP)
    if capture._identity(raw) != reviewed:
        raise Rejected("BACKUP_READBACK_MISMATCH")
    return raw


def bind_plan(workspace, notebook, generation, reviewed_capture_sha256,
              destinations, *, checkpoint=lambda phase: None):
    """Explicit one-time immutable destination choice for an exact committed capture.

    Verify the existing owner capture receipt and independently reread its
    PC generation before committing a new plan receipt. No real NAS I/O,
    automatic retry, overwrite or backup copy. NAS-only still stages from
    the fixture PC artifact; it is not a selected PC replica in that plan.
    """
    capture._notebook(notebook)
    capture._generation(generation)
    if not recovery._digest(reviewed_capture_sha256):
        raise Rejected("BACKUP_RECEIPT_REVIEW_REQUIRED")
    workspace, root = capture._workspace(workspace)
    with owner.ownership(root, initialize=False):
        registry = _registry_locked(root, notebook)
        reviewed = _capture_locked(registry, notebook, generation, reviewed_capture_sha256)
        plan = _build(notebook, generation, reviewed_capture_sha256, reviewed, destinations)
        name = generation + SUFFIX
        if owner.exists(registry / name):
            raise Rejected("BACKUP_PLAN_ALREADY_COMMITTED")
        exact = _pc_exact(workspace, generation, reviewed)
        checkpoint("PLAN_READBACK_VERIFIED")
        if _pc_exact(workspace, generation, reviewed) != exact:
            raise Rejected("BACKUP_READBACK_MISMATCH")
        raw = capture._json(_plan_receipt(plan))
        owner.atomic(registry, name, raw, expected=None)
        checkpoint("PLAN_RECEIPT_COMMITTED")
        return owner.digest(raw)


def read_plan(workspace, notebook, generation, reviewed_plan_receipt_sha256):
    """Reconstruct exact selected plan from local Notes custody, not a replica.

    A damaged or absent PC artifact does not prevent exact plan re-open.
    Remote status never becomes a requirement of local source availability.
    Caller retains reviewed plan receipt digest; no authenticity inferred.
    """
    capture._notebook(notebook)
    capture._generation(generation)
    if not recovery._digest(reviewed_plan_receipt_sha256):
        raise Rejected("BACKUP_PLAN_REVIEW_REQUIRED")
    _, root = capture._workspace(workspace)
    with owner.ownership(root, initialize=False):
        registry = _registry_locked(root, notebook)
        raw = owner.read_file(registry / (generation + SUFFIX), capture.MAX_RECEIPT,
                              private=True)
        if raw is None or owner.digest(raw) != reviewed_plan_receipt_sha256:
            raise Rejected("BACKUP_PLAN_RECEIPT_CHANGED")
        data = m.decode(raw)
        if type(data) is not dict or type(data.get("destinations")) is not list:
            raise Rejected("BACKUP_PLAN_RECEIPT_INVALID")
        digest = data.get("captureReceiptSha256")
        if not recovery._digest(digest):
            raise Rejected("BACKUP_RECEIPT_REVIEW_REQUIRED")
        reviewed = _capture_locked(registry, notebook, generation, digest)
        plan = _build(notebook, generation, digest, reviewed, tuple(data["destinations"]))
        if capture._json(_plan_receipt(plan)) != raw:
            raise Rejected("BACKUP_PLAN_RECEIPT_INVALID")
        return plan


def observe(workspace, notebook, generation, reviewed_plan_receipt_sha256, *,
            simulated_nas_artifacts=None):
    """Sanitized independent destination observation, no authority/remote I/O."""
    try:
        plan = read_plan(workspace, notebook, generation, reviewed_plan_receipt_sha256)
        observations = []
        if "pc-local" in plan.destinations:
            pc = workspace / capture.PC_DIRECTORY / generation
            observations.append(replicas.verify_pc_local(plan, pc))
        if "apollo-nas" in plan.destinations:
            observations.append(replicas.simulate_nas_readback(plan, simulated_nas_artifacts))
        elif simulated_nas_artifacts is not None:
            raise Rejected("BACKUP_DESTINATION_NOT_SELECTED")
        # Owner identity and both receipts must remain exact across readback.
        if read_plan(workspace, notebook, generation, reviewed_plan_receipt_sha256) != plan:
            raise Rejected("BACKUP_PLAN_RECEIPT_CHANGED")
        return {**replicas.status(plan, *observations), "backupScope": capture.SCOPE,
                "generationBound": True}
    except (OSError, ValueError, TypeError, KeyError, UnicodeError, RecursionError):
        return {**recovery._status(), "backupScope": capture.SCOPE,
                "completeNotebookBackup": False, "generationBound": False,
                "pcLocalStatus": "PLAN_REVIEW_REQUIRED",
                "nasFixtureStatus": "PLAN_REVIEW_REQUIRED"}
