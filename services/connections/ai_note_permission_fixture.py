"""III.5a one-note permission rehearsal. No real owner, provider or grant.

This pure fixture produces only simulated states and static synthetic data.
The caller of the harness retains the latest state; no durable spend ledger,
authenticated ingress, protected release barrier or real authorization exists.
"""
from dataclasses import dataclass, replace
import hashlib
import json
import re

from . import ai_enrollment_fixture as enrollment

MAX_TTL = 120_000  # fixture milliseconds, not product policy
FIELDS = ("id", "title", "revision", "body")
_OPERATION = "notes.read"
_PURPOSE = "fixture-read"
_RECORDS = (
    ("n1", 1, "Synthetic lantern", "This is only a synthetic fixture."),
    ("n2", 1, "Excluded sentinel", "This must never be projected by an n1 grant."),
)


def _id(value):
    return type(value) is str and re.fullmatch(r"fixture-[a-z0-9][a-z0-9-]{0,62}", value) is not None


def _tick(value):
    return type(value) is int and 0 <= value <= enrollment.MAX_TICK


def _record(note, revision):
    for ident, rev, title, body in _RECORDS:
        if note == ident and revision == rev:
            return {"id": ident, "revision": rev, "title": title, "body": body}
    return None


def _digest(record):
    return hashlib.sha256(json.dumps(record, sort_keys=True, ensure_ascii=False,
                                    separators=(",", ":")).encode("utf-8")).hexdigest()


@dataclass(frozen=True)
class Scope:
    note: str
    revision: int
    fields: tuple
    audience: str
    purpose: str
    operation: str = _OPERATION


@dataclass(frozen=True)
class Grant:
    identifier: str
    binding: enrollment.Binding
    scope: Scope
    fingerprint: str
    expires: int
    last_tick: int
    state: str = "READY"
    reason: str = ""


def _valid_scope(scope):
    return (type(scope) is Scope
            and type(scope.note) is str
            and scope.note in ("n1", "n2")
            and type(scope.revision) is int and scope.revision == 1
            and type(scope.fields) is tuple and 0 < len(scope.fields) <= len(FIELDS)
            and all(type(f) is str and f in FIELDS for f in scope.fields)
            and len(set(scope.fields)) == len(scope.fields)
            and scope.fields == tuple(f for f in FIELDS if f in scope.fields)
            and _id(scope.audience)
            and type(scope.purpose) is str and scope.purpose == _PURPOSE
            and type(scope.operation) is str and scope.operation == _OPERATION)


def _active(attempt, now):
    return (type(attempt) is enrollment.Attempt and attempt.state == "SIMULATED_BOUND"
            and enrollment._valid_binding(attempt.binding)
            and _tick(now) and _tick(attempt.last_tick) and _tick(attempt.deadline)
            and attempt.last_tick <= now < attempt.deadline)


def issue(identifier, attempt, approved_scope, now, expires):
    """Explicit harness selection; NOT proof of operator consent or enrollment."""
    if (not _id(identifier) or not _valid_scope(approved_scope)
            or not _active(attempt, now) or not _tick(expires)
            or not 0 < expires - now <= MAX_TTL or expires > attempt.deadline):
        raise ValueError("INVALID_FIXTURE_GRANT")
    record = _record(approved_scope.note, approved_scope.revision)
    return Grant(identifier, attempt.binding, approved_scope, _digest(record), expires, now)


def _close(grant, reason):
    return replace(grant, state="CLOSED", reason=reason)


def _check(grant, attempt, now):
    if type(grant) is not Grant:
        raise ValueError("INVALID_FIXTURE_GRANT")
    if grant.state in ("CLOSED", "SPENT"):
        return grant
    if not _tick(now) or now < grant.last_tick:
        return _close(grant, "CLOCK_INVALID")
    grant = replace(grant, last_tick=now)
    if now >= grant.expires:
        return _close(grant, "EXPIRED")
    if not _active(attempt, now) or attempt.binding != grant.binding:
        return _close(grant, "SESSION_INVALID")
    return grant


def reserve(grant, attempt, requested_scope, now):
    """Reserve once before synthetic acquisition; no caller scope escalation."""
    grant = _check(grant, attempt, now)
    if grant.state in ("CLOSED", "SPENT"):
        return grant
    if grant.state != "READY":
        return _close(grant, "REPLAY")
    if not _valid_scope(requested_scope) or requested_scope != grant.scope:
        return _close(grant, "SCOPE_MISMATCH")
    return replace(grant, state="RESERVED")


def acquire(grant, attempt, now):
    """Stage only the immutable synthetic record fingerprint; no result yet."""
    grant = _check(grant, attempt, now)
    if grant.state in ("CLOSED", "SPENT"):
        return grant
    if grant.state != "RESERVED":
        return _close(grant, "TRANSITION_INVALID")
    record = _record(grant.scope.note, grant.scope.revision)
    if record is None or _digest(record) != grant.fingerprint:
        return _close(grant, "RECORD_CHANGED")
    return replace(grant, state="STAGED")


def release(grant, attempt, requested_scope, now):
    """Simulate final scope/session/content recheck, then consume before projection.

    Returned data is static synthetic content for local tests only. No transport.
    """
    grant = _check(grant, attempt, now)
    if grant.state in ("CLOSED", "SPENT"):
        return grant, None
    if grant.state != "STAGED":
        return _close(grant, "TRANSITION_INVALID"), None
    if not _valid_scope(requested_scope) or requested_scope != grant.scope:
        return _close(grant, "SCOPE_MISMATCH"), None
    record = _record(grant.scope.note, grant.scope.revision)
    if record is None or _digest(record) != grant.fingerprint:
        return _close(grant, "RECORD_CHANGED"), None
    spent = replace(grant, state="SPENT", reason="SIMULATED_PROJECTION")
    return spent, {field: record[field] for field in grant.scope.fields}


def revoke(grant):
    if type(grant) is not Grant:
        raise ValueError("INVALID_FIXTURE_GRANT")
    return grant if grant.state in ("CLOSED", "SPENT") else _close(grant, "REVOKED")


def display(grant):
    return {"simulated": True, "state": grant.state, "reason": grant.reason,
            "liveAuthenticated": False, "grantsEnabled": False,
            "externalReleaseEnabled": False, "access": "HOLD"}


def decision(_grant, _request):
    return {"allowed": False, "status": "REFUSED"}
