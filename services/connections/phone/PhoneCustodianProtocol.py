"""Shared PHONE signed-wire primitives; no issuer, key loading, or permissions."""
import hashlib
import json
import re
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey

AUDIENCE = "postapollo.connections.phone.personal-send.v1"
INTENT = "postapollo.connections.phone.send-intent.v1"
ENROLLMENT = "postapollo.connections.phone.role-enrollment.v1"
ROLE_RECORD = "postapollo.connections.phone.signed-record.v1"
ROLE_NAMES = ("requester", "reviewer", "custody-spend", "current-history")
ROLES = {name: AUDIENCE + "/" + name for name in ROLE_NAMES}
HEX64 = re.compile(r"[0-9a-f]{64}\Z")
HEX32 = re.compile(r"[0-9a-f]{32}\Z")
REF = re.compile(r"[A-Za-z0-9_.:-]{1,128}\Z")
MAX = 16384
MAX_LEASE = 120

class PhoneC5Hold(ValueError):
    pass

def _hold(code):
    raise PhoneC5Hold("PHONE_C5_HOLD // " + code) from None

def canonical(value):
    try:
        wire = json.dumps(value, ensure_ascii=True, sort_keys=True,
                          separators=(",", ":"), allow_nan=False).encode("ascii")
        if type(value) is dict and 0 < len(wire) <= MAX:
            return wire
    except (TypeError, ValueError, UnicodeError, OverflowError, RecursionError):
        pass
    _hold("INVALID_CANONICAL_FRAME")

def _unique(pairs):
    value = {}
    for key, item in pairs:
        if key in value:
            _hold("DUPLICATE_FIELD")
        value[key] = item
    return value

def _exact(wire, fields):
    try:
        if type(wire) is not bytes or not 0 < len(wire) <= MAX:
            _hold("WIRE_BOUNDS")
        value = json.loads(wire.decode("ascii"), object_pairs_hook=_unique,
                           parse_constant=lambda _: _hold("NONFINITE"))
        if type(value) is not dict or set(value) != fields or canonical(value) != wire:
            _hold("NONCANONICAL_OR_FIELDS")
        return value
    except (ValueError, UnicodeError, RecursionError, TypeError):
        _hold("FRAME_REFUSED")

def _ref(value, pattern=REF):
    return type(value) is str and pattern.fullmatch(value) is not None

def _counter(value, *, zero=False):
    return type(value) is int and int(not zero) <= value < 2**63

def _sha(value):
    return hashlib.sha256(value).hexdigest()

def _domain(schema):
    return schema.encode("ascii") + b"\x00"

def _hash_fields(domain, value):
    return _sha(_domain(domain) + canonical(value))

def _verify(key, signature, wire, domain):
    if type(key) is not bytes or len(key) != 32 or type(signature) is not bytes or len(signature) != 64:
        _hold("SIGNATURE_BOUNDS")
    try:
        Ed25519PublicKey.from_public_bytes(key).verify(signature, _domain(domain) + wire)
    except (InvalidSignature, ValueError):
        _hold("SIGNATURE_INVALID")


ENROLL_FIELDS = frozenset({"schema","audience","enrollmentRef","principal","profile","routeSha256",
    "hostId","hostReleaseSha256","providerReleaseSha256","historyEpoch","minimumSequence",
    "revocationGeneration","consumers","rolePublicKeys","expiresAt"})

BASE_ROLE_FIELDS = frozenset({"schema","audience","role","decision","intentSha256","consumer",
                             "operationId","grantRef","grantGeneration","revocationGeneration","challenge"})
SPEND_FIELDS = BASE_ROLE_FIELDS | {"historyEpoch","previousHeadSha256","previousSequence","headSha256","sequence"}
HISTORY_FIELDS = BASE_ROLE_FIELDS | {"historyEpoch","headSha256","sequence","queryChallenge","originalState"}
