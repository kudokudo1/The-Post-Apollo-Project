"""III.4a offline lifecycle rehearsal. NOT authentication or an installed host.

All identities/events are synthetic. No real principal is verified, no grants
are created, and no provider, clock, filesystem or network is consulted.
A future trusted owner must supply independent authenticated evidence.
"""
from dataclasses import dataclass, replace
import re

MAX_TICK = 2**53 - 1
MAX_WINDOW = 300_000  # fixture ticks in milliseconds; not product policy
MAX_SEQUENCE = 1_000_000_000
PROVIDERS = ("claude", "chatgpt", "gemini", "forest")


def _integer(value, low, high):
    return type(value) is int and low <= value <= high


def _fixture_id(value):
    return (type(value) is str
            and re.fullmatch(r"fixture-[a-z0-9][a-z0-9-]{0,62}", value) is not None)


@dataclass(frozen=True)
class Binding:
    provider: str
    client: str
    principal: str
    connection: str
    model: str
    session: str
    host_epoch: str
    attempt: str
    challenge: str


def _valid_binding(binding):
    return (type(binding) is Binding
            and type(binding.provider) is str
            and binding.provider in PROVIDERS
            and all(_fixture_id(getattr(binding, field)) for field in
                    ("client", "principal", "connection", "model", "session",
                     "host_epoch", "attempt", "challenge")))


@dataclass(frozen=True)
class Event:
    binding: Binding
    sequence: int
    kind: str


@dataclass(frozen=True)
class Attempt:
    binding: Binding
    deadline: int
    last_tick: int
    sequence: int = 0
    state: str = "WAITING"
    reason: str = ""


def begin(binding, now, deadline):
    """Create a test-only attempt; never restore prior enrollment from disk."""
    if (not _valid_binding(binding) or not _integer(now, 0, MAX_TICK)
            or not _integer(deadline, 1, MAX_TICK)
            or not 0 < deadline - now <= MAX_WINDOW):
        raise ValueError("INVALID_FIXTURE")
    return Attempt(binding, deadline, now)


def _closed(attempt, reason):
    return replace(attempt, state="CLOSED", reason=reason)


def advance(attempt, now, event=None):
    """Pure transition on synthetic evidence, not a trusted event receiver.

    The harness must keep the latest Attempt; old copies cannot establish
    real anti-replay or durable revocation. No external dispatch exists.
    """
    if type(attempt) is not Attempt:
        raise ValueError("INVALID_FIXTURE")
    if attempt.state == "CLOSED":
        return attempt
    if (not _integer(now, 0, MAX_TICK) or now < attempt.last_tick):
        return _closed(attempt, "CLOCK_INVALID")
    attempt = replace(attempt, last_tick=now)
    if now >= attempt.deadline:
        return _closed(attempt, "EXPIRED")
    if event is None:
        return attempt
    if (type(event) is not Event or not _valid_binding(event.binding)
            or event.binding != attempt.binding):
        return _closed(attempt, "BINDING_MISMATCH")
    if (not _integer(event.sequence, 1, MAX_SEQUENCE)
            or event.sequence != attempt.sequence + 1):
        return _closed(attempt, "SEQUENCE_INVALID")
    if type(event.kind) is not str:
        return _closed(attempt, "TRANSITION_INVALID")
    attempt = replace(attempt, sequence=event.sequence)
    if event.kind in ("REVOKE", "HOST_LOST", "SESSION_REPLACED", "DENY"):
        return _closed(attempt, event.kind)
    if event.kind == "FIXTURE_PROOF_ACCEPTED" and attempt.state == "WAITING":
        return replace(attempt, state="SIMULATED_BOUND")
    if event.kind == "FIXTURE_OBSERVED" and attempt.state == "SIMULATED_BOUND":
        return attempt
    return _closed(attempt, "TRANSITION_INVALID")


def display(attempt):
    """Detached fixture status; no identifiers, credentials or grant material."""
    if type(attempt) is not Attempt:
        raise ValueError("INVALID_FIXTURE")
    return {"simulated": True, "state": attempt.state,
            "reason": attempt.reason, "liveAuthenticated": False,
            "enrollmentEnabled": False, "grantsEnabled": False,
            "access": "HOLD"}


def decision(_attempt, _request):
    """Always refuse; the fixture cannot become a positive authorization."""
    return {"allowed": False, "status": "REFUSED"}
