"""Host-only direct-reply port. No CLI, service start, grant or automatic retry.

The existing trusted Phone owner must serialize the entire call with revocation,
resolve the exact authenticated profile/line/recipient and durably reserve an
original operation before dispatch. The current Personal read preference is
not such authority. This module has no production caller.
"""
from dataclasses import dataclass
import hashlib
import json
import re

from BlueFerryHostReadPort import UniqueOwnerBlueFerrySource, _status_ok, _owner_valid
from BlueFerrySocialProjection import MAX_KEY, PROFILE, normalize_threads

OPERATION = "messages.send"
REF = re.compile(r"[A-Za-z0-9_-]{16,96}\Z")
TRANSFER = re.compile(r"/org/bluez/obex/(?:[A-Za-z0-9_]+/)*transfer[0-9]+\Z")

@dataclass(frozen=True, repr=False)
class OriginalReply:
    operation_id: str
    profile: str
    line: str
    conversation: str
    recipient: str
    body: str

def valid_original(original):
    """One syntactic original check, shared by provider and private owner prep."""
    try:
        return (type(original) is OriginalReply
            and all(type(x) is str for x in (original.operation_id, original.profile,
                original.line, original.conversation, original.recipient, original.body))
            and REF.fullmatch(original.operation_id) is not None
            and PROFILE.fullmatch(original.profile) is not None
            and REF.fullmatch(original.line) is not None
            and original.conversation.startswith(original.profile + ":")
            and 0 < len(original.conversation) - len(original.profile) - 1 <= 1024
            and all(ord(c) >= 32 and ord(c) != 127 for c in original.conversation)
            and bool(original.recipient.strip()) and len(original.recipient) <= 254
            and bool(original.body.strip()) and len(original.body.encode("utf-8")) <= 4096
            and not any((ord(c) < 32 and c not in "\n\r\t") or ord(c) == 127 for c in original.body)
            and not any(ord(c) < 32 or ord(c) == 127 for c in original.recipient))
    except (UnicodeError, ValueError, TypeError):
        return False


def original_commitment(original):
    """Exact private original commitment; not a consent or grant receipt."""
    if not valid_original(original):
        raise ValueError("invalid original reply")
    raw = json.dumps([original.operation_id, original.profile, original.line,
                      original.conversation, original.recipient, original.body],
                     ensure_ascii=False, separators=(",",":")).encode("utf-8")
    return hashlib.sha256(raw).hexdigest()


@dataclass(frozen=True, repr=False)
class NotificationOriginalCandidate:
    """Private, non-authorizing resolution; caller must retain the live receipt."""
    incoming_handle: str
    original: OriginalReply


def resolve_notification_original(*, rows, profile, incoming_handle, operation_id, body):
    """Resolve a provider-issued *already authenticated* live notification handle.

    No provider I/O, authorization, signing, storage, or dispatch. Only the
    future protected owner may supply rows from its authorized current profile
    and the handle from its authenticated, unexpired notification receipt.
    Never use display sender/title, contact alias, or notification command argv.
    The owner must recheck that receipt and exact original before reserving send.
    """
    if (type(incoming_handle) is not str or not 0 < len(incoming_handle) <= MAX_KEY
            or any(ord(c) < 32 or ord(c) == 127 for c in incoming_handle)):
        return None
    try:
        projection = normalize_threads(rows, profile_id=profile)
        # Require exactly one raw occurrence, even if the projection safely
        # deduplicates identical display rows. A handle is not a global ID.
        matches = [(thread, message) for thread in rows for message in thread["messages"]
                   if message["handle"] == incoming_handle]
        if len(matches) != 1:
            return None
        thread, message = matches[0]
        if message["outgoing"] is not False or thread["is_group"] or not thread["reply_ready"]:
            return None
        conversations = [item for item in projection["conversations"]
                         if item["nativeKey"] == thread["key"] and item["type"] == "direct"]
        recipients = thread.get("recipients")
        if len(conversations) != 1 or type(recipients) is not list or len(recipients) != 1:
            return None
        # The chosen scope describes the enrolled handset's default messaging
        # route, never a claimed SIM/line/account.
        original = OriginalReply(operation_id, profile, "iphone-default-messaging-v1",
                                 conversations[0]["id"], recipients[0], body)
        return (NotificationOriginalCandidate(incoming_handle, original)
                if valid_original(original) else None)
    except (KeyError, ValueError, TypeError, UnicodeError):
        return None


class BlueFerryReplySource(UniqueOwnerBlueFerrySource):
    """Same existing session bus and unique-owner binding; exact recipient send."""
    def send_direct(self, owner, recipient, body):
        # BlueFerry v0.9.1 Messages1.Send(ss)->s, returns OBEX transfer path.
        # No group confirmation, no unchecked thread-key routing or fallback.
        return self._iface(owner).Send(recipient, body, timeout=60)

def _matches_direct_original(rows, original):
    # Reuse exact existing thread identity and full projection validation.
    projection = normalize_threads(rows, profile_id=original.profile)
    matching = [row for row in projection["conversations"] if row["id"] == original.conversation]
    if len(matching) != 1 or matching[0]["type"] != "direct" or not matching[0]["providerReplyReady"]:
        return False
    native = next(row for row in rows if row["key"] == matching[0]["nativeKey"])
    return native.get("recipients") == [original.recipient]


def reply_for_trusted_host(original, *, source, guard, reserve, finish):
    """Return content-free receipt; callbacks are not themselves authentication.

    Guard is the host-owned exact messages.send grant for original+owner.
    Reserve must atomically reject duplicate IDs and unresolved earlier sends,
    and persist the exact original before accepting. Finish records the terminal
    result; a lost/failed acknowledgment remains UNKNOWN, never a retry.
    """
    def result(state):
        return {"operationId": original.operation_id if isinstance(original, OriginalReply)
                and type(original.operation_id) is str and REF.fullmatch(original.operation_id)
                else "", "state": state}
    if not valid_original(original):
        return result("REFUSED")
    try:
        owner = source.owner()
        if not _owner_valid(owner) or guard(OPERATION, original, owner) is not True:
            return result("AUTHORIZATION_REQUIRED")
        if not _status_ok(source.status(owner), original.profile, "messages.read"):
            return result("PROVIDER_UNAVAILABLE")
        if not _matches_direct_original(source.threads(owner), original):
            return result("THREAD_REFUSED")
        if (source.owner() != owner or not _status_ok(source.status(owner), original.profile, "messages.read")
                or guard(OPERATION, original, owner) is not True):
            return result("PROVIDER_CHANGED")
    except Exception:
        return result("PROVIDER_UNAVAILABLE")
    try:
        if reserve(OPERATION, original, owner) is not True:
            return result("HOLD")
    except Exception:
        return result("UNKNOWN")
    # Any exception once reserved must keep the original held, even if the
    # owner switched or IPC timed out. A sender cannot deduce non-delivery.
    state = "UNKNOWN"
    try:
        # A reservation is not permission to dispatch on a stale provider
        # snapshot. Recheck exact current direct recipient and the host's
        # still-current consent/route after durable reservation.
        if (source.owner() == owner and guard(OPERATION, original, owner) is True
                and _status_ok(source.status(owner), original.profile, "messages.read")
                and _matches_direct_original(source.threads(owner), original)
                and source.owner() == owner
                and _status_ok(source.status(owner), original.profile, "messages.read")
                and guard(OPERATION, original, owner) is True):
            receipt = source.send_direct(owner, original.recipient, original.body)
            if isinstance(receipt, str) and TRANSFER.fullmatch(receipt):
                state = "PROVIDER_ACCEPTED"
    except Exception:
        pass
    try:
        if finish(OPERATION, original, owner, state) is not True:
            return result("UNKNOWN")
    except Exception:
        return result("UNKNOWN")
    return result(state)
