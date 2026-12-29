"""Detached Markdown Notes branch/recovery rehearsal. No persistence or runtime API.

An owner supplies exact verified projections (including notebook scope and the
owner's record digest). This module neither verifies that external authority nor
creates IDs, imports records, writes files, syncs, applies merges or grants access.
Only title/body are editable here; other record fields stay with the owner.
"""
from dataclasses import asdict, dataclass
import hashlib
import hmac
import json
import re

MAX_REVISION = 1_000_000_000
MAX_BODY_UNITS = 1_048_576
MAX_ENVELOPE = 12 * 1024 * 1024


class Rejected(ValueError):
    pass


def _integer(value, minimum, maximum):
    return type(value) is int and minimum <= value <= maximum


def _digest(value):
    return type(value) is str and re.fullmatch(r"[0-9a-f]{64}", value) is not None


def _opaque(value):
    return type(value) is str and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._:-]{0,127}", value) is not None


def _note_id(value):
    return (type(value) is str and re.fullmatch(r"n[1-9][0-9]{0,9}", value) is not None
            and int(value[1:]) <= MAX_REVISION)


def _text(value, max_units, *, body=False):
    if type(value) is not str:
        return False
    try:
        size = len(value.encode("utf-16-le")) // 2
    except UnicodeError:
        return False
    if size > max_units:
        return False
    if body:
        return not re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]", value)
    return bool(value) and value == value.strip() and not re.search(r"[\x00-\x1f\x7f]", value)


def _require_text(title, body):
    if not (_text(title, 120) and _text(body, MAX_BODY_UNITS, body=True)):
        raise Rejected("INVALID_MARKDOWN_CONTENT")


def _encoded(value):
    # This is the candidate's canonical encoding, not the owner's record format.
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"),
                      allow_nan=False).encode("utf-8")


def _sha(raw):
    return hashlib.sha256(raw).hexdigest()


@dataclass(frozen=True)
class Projection:
    notebook: str
    note_id: str
    revision: int
    owner_record_sha256: str
    title: str
    body: str

    def __post_init__(self):
        if not (_opaque(self.notebook) and _note_id(self.note_id)
                and _integer(self.revision, 1, MAX_REVISION) and _digest(self.owner_record_sha256)):
            raise Rejected("INVALID_OWNER_PROJECTION")
        _require_text(self.title, self.body)

    @property
    def identity(self):
        return (self.notebook, self.note_id)

    @property
    def content(self):
        return (self.title, self.body)

    @property
    def sha256(self):
        return _sha(_encoded({"kind": "notes-markdown-projection-v1", **asdict(self)}))


@dataclass(frozen=True)
class Branch:
    branch_id: str
    base: Projection
    sequence: int
    title: str
    body: str

    def __post_init__(self):
        if not (_opaque(self.branch_id) and type(self.base) is Projection
                and _integer(self.sequence, 1, MAX_REVISION)):
            raise Rejected("INVALID_BRANCH")
        _require_text(self.title, self.body)

    @property
    def content(self):
        return (self.title, self.body)

    @property
    def sha256(self):
        return _sha(_branch_bytes(self))


def _branch_bytes(branch):
    return _encoded({"kind": "notes-markdown-branch-v1", "branch": asdict(branch)})


def _require_branch(branch):
    if type(branch) is not Branch:
        raise Rejected("BRANCH_REQUIRED")


def start_branch(base, branch_id, title, body):
    """The first actual offline edit starts a branch; caching alone does not."""
    if type(base) is not Projection:
        raise Rejected("OWNER_PROJECTION_REQUIRED")
    candidate = Branch(branch_id, base, 1, title, body)
    if candidate.content == base.content:
        raise Rejected("NO_OFFLINE_CHANGE")
    return candidate


def edit_branch(branch, expected_sha256, title, body):
    """Advance only this detached draft after checking its exact current state."""
    _require_branch(branch)
    if not _digest(expected_sha256) or not hmac.compare_digest(expected_sha256, branch.sha256):
        raise Rejected("BRANCH_CHANGED")
    _require_text(title, body)
    if (title, body) == branch.content:
        raise Rejected("NO_OFFLINE_CHANGE")
    if branch.sequence >= MAX_REVISION:
        raise Rejected("BRANCH_SEQUENCE_EXHAUSTED")
    return Branch(branch.branch_id, branch.base, branch.sequence + 1, title, body)


@dataclass(frozen=True)
class Reconciliation:
    status: str
    reason: str
    branch: Branch
    current: Projection | None
    conflicts: tuple
    proposed_content: tuple | None

    @property
    def reviewed_current_sha256(self):
        return None if self.current is None else self.current.sha256


@dataclass(frozen=True)
class OwnerAncestryEvidence:
    """Exact endpoints of an ancestry check performed by the owner."""
    base_sha256: str
    current_sha256: str

    def __post_init__(self):
        if not (_digest(self.base_sha256) and _digest(self.current_sha256)):
            raise Rejected("INVALID_ANCESTRY_EVIDENCE")


def plan_reconciliation(branch, current, *, verified_base, ancestry=None):
    """Review-only three-way TITLE/BODY comparison. Never performs a write.

    Even if a revision number is increasing, it is not proof of ancestry.
    A future owner must resolve the exact base through its own trusted history
    and verify that current belongs to that lineage. For different revisions,
    the caller must also supply an ancestry witness bound to both exact
    projection hashes. These are owner observations, not authentication.
    Unsupported bodies or concurrent changes within one field
    require review, rather than speculative line/spreadsheet/diagram merging.
    """
    _require_branch(branch)
    if current is not None and type(current) is not Projection:
        raise Rejected("OWNER_PROJECTION_REQUIRED")

    def result(status, reason, conflicts=(), proposed=None):
        return Reconciliation(status, reason, branch, current, conflicts, proposed)

    base = branch.base
    if current is None:
        return result("HOLD", "CURRENT_DOCUMENT_UNAVAILABLE")
    if current.identity != base.identity:
        return result("HOLD", "DOCUMENT_IDENTITY_MISMATCH")
    if type(verified_base) is not Projection or verified_base != base:
        return result("HOLD", "BASE_NOT_VERIFIED")
    if current.revision < base.revision:
        return result("HOLD", "REVISION_REGRESSED")
    if current.revision == base.revision and current != base:
        return result("HOLD", "SAME_REVISION_CHANGED")
    if current.revision > base.revision and (
            type(ancestry) is not OwnerAncestryEvidence
            or ancestry.base_sha256 != base.sha256
            or ancestry.current_sha256 != current.sha256):
        return result("HOLD", "ANCESTRY_NOT_VERIFIED")

    values = []
    conflicts = []
    for field, original, local, remote in zip(
            ("title", "body"), base.content, branch.content, current.content):
        if local == remote or remote == original:
            values.append(local)
        elif local == original:
            values.append(remote)
        else:
            conflicts.append(field)
    if conflicts:
        return result("CONFLICT", "CONCURRENT_FIELD_CHANGE", tuple(conflicts))
    proposed = tuple(values)
    if proposed == current.content:
        return result("NO_CHANGE", "ALREADY_EQUAL_OR_LOCAL_REVERTED")
    return result("REVIEW", "PROPOSED_TITLE_BODY_CHANGE", proposed=proposed)


def review_matches(plan, branch, current, *, verified_base, ancestry=None):
    """Check a stale review conservatively; owner must still CAS at commit."""
    if type(plan) is not Reconciliation or plan.status != "REVIEW":
        return False
    return plan == plan_reconciliation(branch, current, verified_base=verified_base, ancestry=ancestry)


@dataclass(frozen=True)
class ForkProposal:
    target_notebook: str
    target_note_id: str
    initial_revision: int
    title: str
    body: str
    origin: Projection
    branch_id: str
    origin_branch_sha256: str


def propose_fork(branch, target_notebook, target_note_id):
    """Explicit fork candidate; only the owner can allocate the new identity."""
    _require_branch(branch)
    if not (_opaque(target_notebook) and _note_id(target_note_id)):
        raise Rejected("INVALID_FORK_TARGET")
    if (target_notebook, target_note_id) == branch.base.identity:
        raise Rejected("FORK_REQUIRES_NEW_IDENTITY")
    return ForkProposal(target_notebook, target_note_id, 1, branch.title, branch.body,
                        branch.base, branch.branch_id, branch.sha256)


def pack_branch(branch):
    """Detached exact-byte recovery material, not a full notebook backup."""
    _require_branch(branch)
    raw = _branch_bytes(branch)
    if len(raw) > MAX_ENVELOPE:
        raise Rejected("ENVELOPE_TOO_LARGE")
    return raw, _sha(raw)


def _pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise Rejected("DUPLICATE_ENVELOPE_FIELD")
        result[key] = value
    return result


def _constant(_):
    raise Rejected("INVALID_ENVELOPE_CONSTANT")


def _fields(value, keys):
    if type(value) is not dict or set(value) != set(keys):
        raise Rejected("INVALID_ENVELOPE_FIELDS")


def unpack_branch(raw, *, reviewed_sha256):
    """Reconstruct exactly only with an independently retained reviewed digest.

    A hash proves consistency with those reviewed bytes, not trust, permission,
    confidentiality, or restoration authority. No file is created or restored.
    """
    if type(raw) is not bytes or not 0 < len(raw) <= MAX_ENVELOPE:
        raise Rejected("INVALID_ENVELOPE_BYTES")
    if not _digest(reviewed_sha256) or not hmac.compare_digest(_sha(raw), reviewed_sha256):
        raise Rejected("RECOVERY_DIGEST_MISMATCH")
    try:
        data = json.loads(raw.decode("utf-8", errors="strict"), object_pairs_hook=_pairs,
                          parse_constant=_constant)
    except (UnicodeError, json.JSONDecodeError, RecursionError, ValueError) as exc:
        if isinstance(exc, Rejected):
            raise
        raise Rejected("INVALID_ENVELOPE_JSON") from None
    _fields(data, ("kind", "branch"))
    if data["kind"] != "notes-markdown-branch-v1":
        raise Rejected("UNSUPPORTED_ENVELOPE")
    draft = data["branch"]
    _fields(draft, ("branch_id", "base", "sequence", "title", "body"))
    _fields(draft["base"], ("notebook", "note_id", "revision", "owner_record_sha256", "title", "body"))
    branch = Branch(draft["branch_id"], Projection(**draft["base"]), draft["sequence"],
                    draft["title"], draft["body"])
    if _branch_bytes(branch) != raw:
        raise Rejected("NONCANONICAL_ENVELOPE")
    return branch
