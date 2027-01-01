"""Strict PRIVATE readback of an exact BlueFerry popup binding; no authority.

The installed, independently authenticated provider/notification server relay
must supply exact transport owners and fresh challenge from its protected
request. These fields are *not* independently verified by this wire parser.
No host, UI, D-Bus client, credential, grant, dispatch or history persistence.
"""
from dataclasses import dataclass, field
import json
import re

from BlueFerryHostReadPort import _owner_valid
from BlueFerrySocialProjection import MAX_KEY, PROFILE

SCHEMA = "post-apollo.blueferry-notification-binding.v1"
HEX64 = re.compile(r"[0-9a-f]{64}\Z")
FIELDS = {"schema", "notificationId", "token", "challenge", "profile", "incomingHandle"}


@dataclass(frozen=True, slots=True, repr=False)
class PrivateNotificationBinding:
    notification_id: int
    token: str = field(repr=False)
    challenge: str = field(repr=False)
    profile: str = field(repr=False)
    incoming_handle: str = field(repr=False)
    provider_owner: str = field(repr=False)
    server_owner: str = field(repr=False)


def _unique_pairs(pairs):
    result = {}
    for name, value in pairs:
        if name in result:
            raise ValueError("duplicate wire field")
        result[name] = value
    return result


def parse_binding(raw, *, notification_id, token, challenge, profile, provider_owner, server_owner):
    """Match a returned binding against an exact private request.

    Only a separately verified owner may treat this as provider observation.
    In particular the public libnotify hint is NOT receipt provenance.
    """
    try:
        if (type(notification_id) is not int or not 0 < notification_id < 2**32
                or type(token) is not str or not HEX64.fullmatch(token)
                or type(challenge) is not str or not HEX64.fullmatch(challenge)
                or type(profile) is not str or not PROFILE.fullmatch(profile)
                or not _owner_valid(provider_owner) or not _owner_valid(server_owner)
                or provider_owner == server_owner or not isinstance(raw, str)
                or len(raw.encode("utf-8")) > 8192):
            return None
        value = json.loads(raw, object_pairs_hook=_unique_pairs,
                           parse_constant=lambda _: (_ for _ in ()).throw(ValueError("nonfinite")))
        if (type(value) is not dict or set(value) != FIELDS or value["schema"] != SCHEMA
                or type(value["notificationId"]) is not int or value["notificationId"] != notification_id
                or value["token"] != token or value["challenge"] != challenge or value["profile"] != profile):
            return None
        handle = value["incomingHandle"]
        if (type(handle) is not str or not 0 < len(handle) <= MAX_KEY
                or any(ord(c) < 32 or ord(c) == 127 for c in handle)):
            return None
        return PrivateNotificationBinding(notification_id, token, challenge, profile, handle,
                                          provider_owner, server_owner)
    except (ValueError, TypeError, UnicodeError, RecursionError):
        return None


def same_live_binding(before, after):
    """A fresh provider challenge must resolve to the same live card identity."""
    if type(before) is not PrivateNotificationBinding or type(after) is not PrivateNotificationBinding:
        return False
    return (before.challenge != after.challenge
            and before.notification_id == after.notification_id
            and before.token == after.token and before.profile == after.profile
            and before.incoming_handle == after.incoming_handle
            and before.provider_owner == after.provider_owner
            and before.server_owner == after.server_owner)
