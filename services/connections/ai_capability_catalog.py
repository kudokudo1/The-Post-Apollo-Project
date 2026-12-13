"""III.2 isolated AI capability catalog; NOT an installed broker.

No owner invocation, storage, transport, credential handling or grant issuance.
The input is untrusted JSON bytes. Shape validity never implies permission.
Only the local operator/control-plane candidate may inspect catalog metadata.
"""
import hashlib
import json
import re

CONTRACT = "pa.ai-capability.v0"
MAX_FRAME = 4096
MAX_NESTING = 8
MAX_ID = 1_000_000_000

# Immutable rows: internal operation, prospective wire spelling, owner, required fields.
_ROWS = (
    ("knowledge.list", "knowledge_list", "knowledge", ()),
    ("knowledge.search", "knowledge_search", "knowledge", ("query",)),
    ("knowledge.read", "knowledge_read", "knowledge", ("document",)),
    ("notes.list", "notes_list", "notes", ()),
    ("notes.search", "notes_search", "notes", ("query",)),
    ("notes.read", "notes_read", "notes", ("note", "revision")),
)


def catalog():
    """Detached descriptive metadata; not a tool discovery response or a grant."""
    return tuple({"capability": op, "wireName": wire, "owner": owner,
                  "requiredArguments": list(fields), "readOnly": True,
                  "enabled": False, "state": "HOLD"}
                 for op, wire, owner, fields in _ROWS)


def _pairs(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError("duplicate key")
        result[key] = value
    return result


def _constant(_):
    raise ValueError("nonfinite constant")


def _text(value, limit):
    if type(value) is not str or not value.strip():
        return False
    try:
        units = len(value.encode("utf-16-le", errors="strict")) // 2
    except UnicodeError:
        return False
    return units <= limit and not re.search(r"[\x00-\x1f\x7f]", value)


def _document(value):
    # Opaque owner-relative identifier syntax, NOT a path authorization.
    if not _text(value, 240):
        return False
    parts = value.split("/")
    return (len(parts) >= 2
            and all(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]*", p)
                    for p in parts)
            and parts[-1].endswith(".md"))


def _note(value):
    return (type(value) is str
            and re.fullmatch(r"n[1-9][0-9]{0,9}", value) is not None
            and int(value[1:]) <= MAX_ID)


def _bounded_nesting(source):
    """Limit JSON container depth independently of interpreter recursion limits."""
    depth = 0
    quoted = False
    escaped = False
    for char in source:
        if quoted:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                quoted = False
        elif char == '"':
            quoted = True
        elif char in "[{":
            depth += 1
            if depth > MAX_NESTING:
                return False
        elif char in "]}":
            depth -= 1
            if depth < 0:
                return False
    # json.loads still validates matching delimiters and all JSON syntax.
    return depth == 0 and not quoted


def inspect_request(raw):
    """Local fixture classification only; never expose these reasons remotely."""
    if type(raw) is not bytes or not 0 < len(raw) <= MAX_FRAME:
        return "INVALID_FRAME"
    try:
        source = raw.decode("utf-8", errors="strict")
        if not _bounded_nesting(source):
            return "INVALID_FRAME"
        req = json.loads(source,
                         object_pairs_hook=_pairs, parse_constant=_constant)
    except (ValueError, UnicodeError, RecursionError):
        return "INVALID_FRAME"
    if type(req) is not dict or set(req) != {"contract", "capability", "arguments"}:
        return "INVALID_SHAPE"
    if req["contract"] != CONTRACT or type(req["capability"]) is not str:
        return "INVALID_SHAPE"
    row = next((r for r in _ROWS if r[0] == req["capability"]), None)
    if row is None:
        return "UNKNOWN_CAPABILITY"
    args = req["arguments"]
    if type(args) is not dict or set(args) != set(row[3]):
        return "INVALID_SHAPE"
    op = row[0]
    if op.endswith(".search") and not _text(args["query"], 120 if op.startswith("knowledge.") else 160):
        return "INVALID_ARGUMENT"
    if op == "knowledge.read" and not _document(args["document"]):
        return "INVALID_ARGUMENT"
    if op == "notes.read" and (not _note(args["note"])
            or type(args["revision"]) is not int
            or not 1 <= args["revision"] <= MAX_ID):
        return "INVALID_ARGUMENT"
    return "VALID_SHAPE"


def decide(raw):
    """Uniform, detached denial regardless of shape; no dispatch or data release.

    No caller-supplied identity, grant, purpose or session is admitted here.
    Future owner-approved authenticated admission is deliberately absent.
    """
    inspect_request(raw)
    return {"contract": CONTRACT, "allowed": False, "status": "REFUSED"}


NOTE_RELEASE_INTENT = "pa.ai-note-release-intent.v0"
_NOTE_FIELDS = ("id", "title", "revision", "body")


def inspect_note_release_intent(raw):
    """Return a local correlation digest or None; NEVER consent or a permit.

    Input is untrusted review intent. The digest covers normalized scope, not
    an original protected operation ID, currentness, authenticity or authority.
    No owner invocation, persisted state, signature, transport or disclosure.
    """
    if type(raw) is not bytes or not 0 < len(raw) <= MAX_FRAME:
        return None
    try:
        source = raw.decode("utf-8", errors="strict")
        if not _bounded_nesting(source):
            return None
        req = json.loads(source, object_pairs_hook=_pairs, parse_constant=_constant)
        if type(req) is not dict or set(req) != {
            "contract", "capability", "arguments", "sourceHash", "fields", "seconds",
            "uses", "requestedAdapter", "purpose", "audience"
        }:
            return None
        if (req["contract"] != NOTE_RELEASE_INTENT or req["capability"] != "notes.read"
                or req["requestedAdapter"] != "claude-code" or req["purpose"] != "note-retrieval"
                or req["audience"] != "unverified" or type(req["uses"]) is not int or req["uses"] != 1
                or type(req["seconds"]) is not int or req["seconds"] not in (30, 60, 120)
                or type(req["sourceHash"]) is not str or not re.fullmatch(r"[0-9a-f]{64}", req["sourceHash"])):
            return None
        fields = req["fields"]
        if (type(fields) is not list or not 1 <= len(fields) <= 4
                or any(type(f) is not str or f not in _NOTE_FIELDS for f in fields)
                or fields != [f for f in _NOTE_FIELDS if f in fields]):
            return None
        operation = {"contract": CONTRACT, "capability": req["capability"], "arguments": req["arguments"]}
        if inspect_request(json.dumps(operation, ensure_ascii=True).encode("ascii")) != "VALID_SHAPE":
            return None
        canonical = json.dumps(req, sort_keys=True, ensure_ascii=True, separators=(",", ":")).encode("ascii")
        return {"intentDigest": hashlib.sha256(canonical).hexdigest(), "allowed": False,
                "status": "RECIPIENT_AND_CONSENT_UNVERIFIED_HOLD"}
    except (ValueError, UnicodeError, RecursionError, TypeError, OverflowError):
        return None
