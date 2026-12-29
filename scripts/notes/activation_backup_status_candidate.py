"""Explicit N3g attachment-preactivation receipt review, disposable only.

Not a general notebook backup target, receipt registry, credential grant,
restore/capture API or mounted operation. The caller retains the exact
existing owner receipt; the only slot choices are the owner's fixed active
backup and its exact content-addressed retained archive.
"""
import base64
import json

import json_writer_authority as owner
import recovery_status_candidate as recovery


def _source_hash(value):
    return type(value) is str and (recovery._digest(value) or value == "ABSENT")


def _receipt_ok(receipt, slot):
    return (type(slot) is str and slot in ("active", "retained")
            and type(receipt) is dict and set(receipt) == {
                "sourceHash", "backupHash", "backupBytes"}
            and _source_hash(receipt["sourceHash"])
            and recovery._digest(receipt["backupHash"])
            and type(receipt["backupBytes"]) is int
            and 0 < receipt["backupBytes"] <= owner.MAX_ACTIVATION_BACKUP)


def _exact_b64(value, limit):
    if (type(value) is not str or not 0 < len(value) <= 4 * ((limit + 2) // 3)):
        raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
    try:
        raw = base64.b64decode(value, validate=True)
    except (TypeError, ValueError):
        raise owner.Rejected("INVALID_ACTIVATION_BACKUP") from None
    if not 0 < len(raw) <= limit or base64.b64encode(raw).decode("ascii") != value:
        raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
    return raw


def _verify_receipt_bytes(encoded, receipt):
    if len(encoded) != receipt["backupBytes"] or owner.digest(encoded) != receipt["backupHash"]:
        raise owner.Rejected("ACTIVATION_BACKUP_RECEIPT_CHANGED")
    # Strictly read the existing N3g snapshot format; reuse its source,
    # reserved reference, content-address and media validators. This is
    # local exact-byte consistency with the caller's reviewed receipt, not
    # signature, operator enrollment, authenticity or a custody proof.
    snapshot = owner.migration.decode(encoded)
    if (type(snapshot) is not dict or set(snapshot) != {
            "version", "sourceHash", "source", "owner", "assets"}
            or type(snapshot["version"]) is not int or snapshot["version"] != 1
            or snapshot["sourceHash"] != receipt["sourceHash"]
            or _exact_b64(snapshot["owner"], 4096) != owner.JSON_OWNER):
        raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
    if snapshot["source"] is None:
        if receipt["sourceHash"] != "ABSENT":
            raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
        source = None
        model = {"notes": []}
    else:
        source = _exact_b64(snapshot["source"], owner.MAX_SOURCE)
        if owner.digest(source) != receipt["sourceHash"]:
            raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
        _, model = owner.migration.legacy(source)
    assets = snapshot["assets"]
    storage = owner.attachment_storage
    if type(assets) is not dict or len(assets) > storage.MAX_ASSETS:
        raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
    total = 0
    with owner.attachment_errors():
        for name, content in assets.items():
            if type(name) is not str or storage.NAME.fullmatch(name) is None:
                raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
            raw = _exact_b64(content, storage.MAX_BYTES)
            total += len(raw)
            if total > storage.MAX_TOTAL or storage.sha(raw) != name.split(".")[0]:
                raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
            owner.attachment_media.validate(name.rsplit(".", 1)[1], raw)
        if any(ref[6:] not in assets for ref in storage.references(model)):
            raise owner.Rejected("INVALID_ACTIVATION_BACKUP")
    canonical = (json.dumps(snapshot, sort_keys=True, separators=(",", ":")) + "\n").encode("ascii")
    if canonical != encoded:
        raise owner.Rejected("INVALID_ACTIVATION_BACKUP")


def observe_activation_backup_receipt(root, reviewed_source_sha256, receipt, slot):
    """Review exactly one existing owner-produced activation backup receipt.

    No path is accepted in the selection: active or retained are fixed
    owner's filenames. A retained archive is looked up only by the reviewed
    receipt's exact hash, never directory discovery or fallback. Use the
    real noninitializing writer lock; do not capture, archive, activate,
    restore or access real keys. All output remains sanitized and inert.
    """
    out = recovery._status()
    if not _source_hash(reviewed_source_sha256):
        out["sourceStatus"] = "SOURCE_REVIEW_REQUIRED"
        return out
    if not _receipt_ok(receipt, slot):
        out["backupStatus"] = "LOCAL_ACTIVATION_BACKUP_RECEIPT_REQUIRED"
        return out
    try:
        with owner.ownership(root, initialize=False):
            current = owner.current(root)
            if owner.digest(current) != reviewed_source_sha256:
                out["sourceStatus"] = "SOURCE_CHANGED"
                return out
            if current is not None:
                owner.migration.legacy(current)
            out["sourceStatus"] = ("JSON_SOURCE_EMPTY" if current is None
                                   else "JSON_REVIEWED_SOURCE")
            name = owner.ACTIVATION_BACKUP
            if slot == "retained":
                name += "." + receipt["backupHash"] + ".retained"
            try:
                encoded = owner.read_file(root / name, owner.MAX_ACTIVATION_BACKUP,
                                          private=True)
                if encoded is None:
                    out["backupStatus"] = "LOCAL_ACTIVATION_BACKUP_UNAVAILABLE"
                    return out
                _verify_receipt_bytes(encoded, receipt)
            except (OSError, ValueError, TypeError, KeyError, UnicodeError, RecursionError):
                out["backupStatus"] = "LOCAL_ACTIVATION_BACKUP_UNVERIFIED"
                return out
            if receipt["sourceHash"] != reviewed_source_sha256:
                # Historical exact receipt only; never claim it can restore
                # the current notebook or that it is a general backup.
                out["backupStatus"] = "LOCAL_ACTIVATION_BACKUP_HISTORICAL"
                return out
            try:
                with owner.attachment_errors():
                    # Existing snapshot generator is read-only; reconstruct
                    # the legacy activation snapshot shape with current
                    # source and actual assets. The marker may now be strict,
                    # but the stored historical marker was explicitly legacy.
                    inspected = owner.activation_snapshot_locked(root, current, owner.JSON_OWNER)
            except (OSError, ValueError, TypeError, KeyError, UnicodeError):
                out["backupStatus"] = "LOCAL_ACTIVATION_BACKUP_INVENTORY_REVIEW"
                return out
            out["backupStatus"] = (
                "LOCAL_ACTIVATION_BACKUP_SOURCE_ASSETS_MATCH" if inspected == encoded
                else "LOCAL_ACTIVATION_BACKUP_ASSETS_CHANGED")
            return out
    except (OSError, ValueError, TypeError, KeyError) as error:
        return {**recovery._status(), "sourceStatus": recovery._source_error(owner, error)}
