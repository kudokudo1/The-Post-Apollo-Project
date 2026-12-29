"""Notes backup destination rehearsal; no live I/O or authority.

Notes remains the only writer. These immutable reviewed artifact identities
describe backup replicas, not sync peers or a new primary. Local filesystem
readback is restricted to a caller-owned disposable private directory with
fixed names; NAS is an explicitly simulated response, never a connection.
"""
from dataclasses import dataclass
from pathlib import Path
import json
import re
import sqlite3

import json_writer_authority as owner
import activation_backup_status_candidate as activation
import recovery_status_candidate as recovery
import record_lineage_candidate as lineage
import offline_branch_candidate as branches

m = owner.migration
Rejected = owner.Rejected
MAX_BRANCH = 16 * 1024 * 1024
SLOTS = ("pc-local", "apollo-nas")
FILES = {"activation.json": owner.MAX_ACTIVATION_BACKUP,
         "snapshot.json": owner.MAX_ACTIVATION_BACKUP,
         "candidate.db": m.MAX_DB, "branch.json": MAX_BRANCH}


@dataclass(frozen=True)
class Artifact:
    name: str
    sha256: str
    size: int


@dataclass(frozen=True)
class Plan:
    version: int
    destinations: tuple
    source_sha256: str
    asset_manifest_sha256: str
    lineage_scope: tuple
    artifacts: tuple
    generation_scope: tuple = ()

    @property
    def plan_sha256(self):
        payload = {"version": self.version, "destinations": self.destinations,
                   "source": self.source_sha256, "assets": self.asset_manifest_sha256,
                   "lineage": self.lineage_scope,
                   "artifacts": [(a.name, a.sha256, a.size) for a in self.artifacts]}
        if self.version == 2:
            payload["generation"] = self.generation_scope
        return _hash(payload)


@dataclass(frozen=True)
class Readback:
    destination: str
    plan_sha256: str
    state: str


def _hash(value):
    return owner.digest(json.dumps(value, sort_keys=True, separators=(",", ":"))
                        .encode("ascii"))


def _artifact(name, raw):
    if name not in FILES or type(raw) is not bytes or not 0 < len(raw) <= FILES[name]:
        raise Rejected("BACKUP_ARTIFACT_INVALID")
    return Artifact(name, owner.digest(raw), len(raw))


def _settled(root):
    if any((root / ("candidate.db" + suffix)).exists() or
           (root / ("candidate.db" + suffix)).is_symlink()
           for suffix in ("-wal", "-shm", "-journal")):
        raise Rejected("UNSETTLED_DATABASE")


def prepare_plan(owner_root, reviewed_source, activation_receipt, slot,
                 destinations, *, lineage_root=None, reviewed_tip=None,
                 reviewed_branch_sha256=None, checkpoint_id=None,
                 checkpoint_sha256=None):
    """Read exact existing owner artifact, optionally independent SQLite evidence.

    The optional candidate is not activated and has its own witnessed notebook
    scope. It is NOT assumed to be the JSON owner's current version. This is
    evidence of an explicitly listed artifact set, not full notebook coverage.
    """
    if (type(destinations) is not tuple or not destinations or
            destinations != tuple(d for d in SLOTS if d in destinations)):
        raise Rejected("BACKUP_DESTINATION_SELECTION_REQUIRED")
    if not activation._receipt_ok(activation_receipt, slot):
        raise Rejected("BACKUP_RECEIPT_REQUIRED")
    if not activation._source_hash(reviewed_source):
        raise Rejected("SOURCE_REVIEW_REQUIRED")
    with owner.ownership(owner_root, initialize=False):
        raw = owner.current(owner_root)
        if owner.digest(raw) != reviewed_source:
            raise Rejected("SOURCE_CHANGED")
        name = owner.ACTIVATION_BACKUP
        if slot == "retained":
            name += "." + activation_receipt["backupHash"] + ".retained"
        snapshot = owner.read_file(owner_root / name, FILES["activation.json"], private=True)
        if snapshot is None:
            raise Rejected("BACKUP_RECEIPT_UNAVAILABLE")
        activation._verify_receipt_bytes(snapshot, activation_receipt)
        # Require exact current source AND inventory, rather than promoting
        # historical activation receipts to today's backup plan.
        if owner.activation_snapshot_locked(owner_root, raw, owner.JSON_OWNER) != snapshot:
            raise Rejected("BACKUP_SOURCE_OR_ASSETS_CHANGED")
    data = m.decode(snapshot)
    # Exact hashes are bound in the activation artifact; separate inventory
    # identity describes the complete captured set, including unreferenced assets.
    assets = _hash(data["assets"])
    artifacts = [_artifact("activation.json", snapshot)]
    scope = ()
    if lineage_root is not None:
        if (type(reviewed_tip) is not lineage.Tip or
                not recovery._digest(reviewed_branch_sha256) or
                type(checkpoint_id) is not int or
                not recovery._digest(checkpoint_sha256)):
            raise Rejected("LINEAGE_REVIEW_REQUIRED")
        root = m.directory(lineage_root)
        _settled(root)
        db = m.read_private(root / "candidate.db", m.MAX_DB)
        branch_raw = m.read_private(root / "branch.json", MAX_BRANCH)
        con = sqlite3.connect((root / "candidate.db").as_uri() + "?mode=ro", uri=True)
        try:
            con.execute("PRAGMA query_only=ON")
            if (con.execute("PRAGMA integrity_check").fetchall() != [("ok",)] or
                    con.execute("PRAGMA foreign_key_check").fetchone()):
                raise Rejected("LINEAGE_DATABASE_INVALID")
            result = recovery.observe_candidate_recovery(
                con, reviewed_tip.notebook, reviewed_tip, branch_raw,
                reviewed_branch_sha256, checkpoint_id=checkpoint_id,
                reviewed_checkpoint_sha256=checkpoint_sha256)
            if (result["lineageStatus"] != "LOCAL_LINEAGE_VERIFIED" or
                    result["compositionStatus"] != "LOCAL_COMPOSITION_VERIFIED"):
                raise Rejected("LINEAGE_REVIEW_REQUIRED")
        finally:
            con.close()
        _settled(root)
        if (m.read_private(root / "candidate.db", m.MAX_DB) != db or
                m.read_private(root / "branch.json", MAX_BRANCH) != branch_raw):
            raise Rejected("LINEAGE_ARTIFACT_CHANGED")
        scope = (reviewed_tip.notebook, reviewed_tip.note_id, reviewed_tip.revision,
                 reviewed_tip.sha256, reviewed_branch_sha256, checkpoint_id,
                 checkpoint_sha256)
        artifacts.extend((_artifact("candidate.db", db), _artifact("branch.json", branch_raw)))
    elif any(x is not None for x in (reviewed_tip, reviewed_branch_sha256,
                                      checkpoint_id, checkpoint_sha256)):
        raise Rejected("LINEAGE_REVIEW_REQUIRED")
    # Owner could advance during the separate read-only candidate inspection.
    # Never silently claim current state if the source/assets have changed.
    with owner.ownership(owner_root, initialize=False):
        latest = owner.current(owner_root)
        if owner.activation_snapshot_locked(owner_root, latest, owner.JSON_OWNER) != snapshot:
            raise Rejected("BACKUP_SOURCE_OR_ASSETS_CHANGED")
    return Plan(1, destinations, reviewed_source, assets, scope, tuple(artifacts))


def _valid(plan):
    return (type(plan) is Plan and type(plan.version) is int and plan.version in (1, 2) and
            type(plan.generation_scope) is tuple and
            ((plan.version == 1 and plan.generation_scope == ()) or
             (plan.version == 2 and plan.lineage_scope == () and
              len(plan.generation_scope) == 5 and
              type(plan.generation_scope[0]) is str and
              re.fullmatch(r"nb-[0-9a-f]{32}", plan.generation_scope[0]) is not None and
              type(plan.generation_scope[1]) is str and
              re.fullmatch(r"g-[0-9a-f]{32}", plan.generation_scope[1]) is not None and
              all(recovery._digest(x) for x in plan.generation_scope[2:]) and
              plan.generation_scope[3] in (owner.digest(owner.JSON_OWNER),
                                           owner.digest(owner.STRICT_OWNER)))) and
            type(plan.destinations) is tuple and bool(plan.destinations) and
            plan.destinations == tuple(d for d in SLOTS if d in plan.destinations) and
            activation._source_hash(plan.source_sha256) and
            recovery._digest(plan.asset_manifest_sha256) and
            type(plan.lineage_scope) is tuple and
            (not plan.lineage_scope or (
                len(plan.lineage_scope) == 7 and
                branches._opaque(plan.lineage_scope[0]) and
                branches._note_id(plan.lineage_scope[1]) and
                branches._integer(plan.lineage_scope[2], 1, branches.MAX_REVISION) and
                recovery._digest(plan.lineage_scope[3]) and
                recovery._digest(plan.lineage_scope[4]) and
                type(plan.lineage_scope[5]) is int and plan.lineage_scope[5] > 0 and
                recovery._digest(plan.lineage_scope[6]))) and
            type(plan.artifacts) is tuple and
            all(type(a) is Artifact and a.name in FILES and recovery._digest(a.sha256)
                and type(a.size) is int and 0 < a.size <= FILES[a.name]
                for a in plan.artifacts) and
            tuple(a.name for a in plan.artifacts) ==
            (("snapshot.json",) if plan.version == 2 else
             (("activation.json", "candidate.db", "branch.json") if plan.lineage_scope
              else ("activation.json",))))


def _selected(plan, destination):
    if not _valid(plan) or destination not in plan.destinations:
        raise Rejected("BACKUP_PLAN_REVIEW_REQUIRED")


def verify_pc_local(plan, root):
    """Independently reopen fixed artifacts, not receipt metadata alone."""
    _selected(plan, "pc-local")
    try:
        root = m.directory(root)
        expected = {a.name for a in plan.artifacts}
        if set(p.name for p in root.iterdir()) != expected:
            raise Rejected("REPLICA_ARTIFACT_SET_MISMATCH")
        for a in plan.artifacts:
            if _artifact(a.name, m.read_private(root / a.name, FILES[a.name])) != a:
                raise Rejected("REPLICA_ARTIFACT_CHANGED")
        state = "LOCAL_EXACT_READBACK"
    except (OSError, ValueError, TypeError):
        state = "LOCAL_REVIEW_REQUIRED"
    return Readback("pc-local", plan.plan_sha256, state)


def simulate_nas_readback(plan, artifacts=None):
    """Simulated bytes ONLY: no endpoint, access, key, grant or adapter IO.

    This exercises the future adapter's required independent data readback
    semantics. It can never establish real remote custody or backup readiness.
    """
    _selected(plan, "apollo-nas")
    state = "NAS_FIXTURE_UNAVAILABLE"
    if artifacts is not None:
        try:
            if (type(artifacts) is not dict or
                    set(artifacts) != {a.name for a in plan.artifacts} or
                    any(_artifact(a.name, artifacts[a.name]) != a for a in plan.artifacts)):
                raise Rejected("REPLICA_ARTIFACT_CHANGED")
            state = "NAS_FIXTURE_EXACT_READBACK"
        except (ValueError, TypeError):
            state = "NAS_FIXTURE_REVIEW_REQUIRED"
    return Readback("apollo-nas", plan.plan_sha256, state)


def status(plan, *observations):
    """Sanitized independent receipt projection; no authority or auto retry."""
    if not _valid(plan):
        raise Rejected("BACKUP_PLAN_REVIEW_REQUIRED")
    states = {d: "NOT_REVIEWED" if d in plan.destinations else "NOT_SELECTED" for d in SLOTS}
    seen = set()
    allowed = {"pc-local": {"LOCAL_EXACT_READBACK", "LOCAL_REVIEW_REQUIRED"},
               "apollo-nas": {"NAS_FIXTURE_UNAVAILABLE", "NAS_FIXTURE_EXACT_READBACK",
                              "NAS_FIXTURE_REVIEW_REQUIRED"}}
    for observation in observations:
        if (type(observation) is not Readback or observation.destination not in plan.destinations
                or observation.destination in seen or observation.plan_sha256 != plan.plan_sha256
                or observation.state not in allowed[observation.destination]):
            raise Rejected("BACKUP_READBACK_REVIEW_REQUIRED")
        seen.add(observation.destination)
        states[observation.destination] = observation.state
    return {**recovery._status(), "backupStatus": "BACKUP_ARTIFACT_SET_ONLY",
            "pcLocalStatus": states["pc-local"], "nasFixtureStatus": states["apollo-nas"],
            "lineageIncluded": bool(plan.lineage_scope), "completeNotebookBackup": False}
