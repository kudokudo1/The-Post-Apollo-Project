#!/usr/bin/env python3
"""Resolve one sender-declared profile to a paired phone's presentation label.

No message body, contact, provider action, raw address, or permission is read
or emitted. The hint is not authenticated and never grants any authority.
"""
import json
import sys
import unicodedata

from PhoneDeviceObservation import PROFILE, observe
from PhoneNickname import action


def resolve(profile, *, observer=observe, nickname=action):
    refused = {"schema": "post-apollo.phone.notification-label.v1",
               "profileId": "", "state": "UNAVAILABLE", "name": ""}
    if not isinstance(profile, str) or not PROFILE.fullmatch(profile):
        return refused

    def paired(value):
        return (isinstance(value, dict)
                and value.get("schema") == "post-apollo.phone.device-observation.v0"
                and value.get("execution") == "READ_ONLY_DEVICE_OBSERVATION"
                and value.get("profileId") == profile
                and value.get("state") in ("BLUETOOTH_CONNECTED", "PAIRED_OFFLINE")
                and value.get("contentAccessEnabled") is False
                and value.get("trustedPhoneLink") == "UNVERIFIED")

    def label(value, limit):
        return (isinstance(value, str) and 0 < len(value) <= limit
                and value == value.strip() and value.isprintable()
                and not any(unicodedata.category(c).startswith("C") for c in value))

    try:
        # Nickname owner rechecks paired identity before opening its bounded
        # private label-only store. Check again before releasing any label.
        result = nickname(["--read", profile], observer=observer)
        current = observer()
        if not paired(current):
            return refused
        if (isinstance(result, dict)
                and result.get("schema") == "post-apollo.phone.nickname-action.v0"
                and result.get("execution") == "LOCAL_DISPLAY_METADATA"
                and result.get("profileId") == profile
                and result.get("state") == "PRESENT"
                and result.get("contentAccessEnabled") is False
                and result.get("trustedPhoneLink") == "UNVERIFIED"
                and label(result.get("nickname"), 40)):
            name = result["nickname"]
        else:
            name = current.get("displayName")
            if not label(name, 56):
                return refused
        return {"schema": refused["schema"], "profileId": profile,
                "state": "MATCHED", "name": name}
    except Exception:
        return refused


if __name__ == "__main__":
    result = resolve(sys.argv[1] if len(sys.argv) == 2 else "")
    print(json.dumps(result, ensure_ascii=False))
    sys.exit(0 if result["state"] == "MATCHED" else 2)
