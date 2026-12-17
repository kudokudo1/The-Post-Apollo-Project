"""Fixture-only independent checkpoint witness, no file writes/reader authority."""
from dataclasses import dataclass
import hashlib
import json
import os
from pathlib import Path
import re
import stat

CHUNK = 128 * 1024
# This larger profile exists only in the disposable runner and keeps the
# <=2MiB per-record/128KiB chunk caps unchanged. No larger full fallback.
CHECKPOINT_CAP = (512 if os.environ.get("GITW_FIXTURE_REALISTIC") == "1" else 64) * 1024 * 1024
RECORD_CAP = 2 * 1024 * 1024
SIDECAR_CAP = 1024 * 1024
HEADER = re.compile(rb'\{"schemaVersion":1,"checkpointGeneration":([1-9][0-9]{0,8}),"entries":\[')


def identity(info):
    return info.st_dev, info.st_ino, info.st_size, info.st_ctime_ns, info.st_mtime_ns


def regular_open(file, cap):
    fd = os.open(file, os.O_RDONLY | os.O_NOFOLLOW | os.O_CLOEXEC)
    stream = os.fdopen(fd, "rb")
    info = os.fstat(fd)
    if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid()
            or info.st_nlink != 1 or not 0 < info.st_size <= cap):
        stream.close()
        raise ValueError("managed regular file outside bound")
    return stream, identity(info)


def stable(file, stream, expected):
    return identity(os.fstat(stream.fileno())) == expected == identity(file.lstat())


@dataclass(frozen=True)
class Witness:
    generation: int
    file: tuple
    digest: bytes
    ids: frozenset
    session: str
    projected: tuple = ()
    slots: tuple = ()


def observe_checkpoint(base, session, cancelled=lambda: False, projected=False):
    """Validate once record by record. No decoded records outlive the scan."""
    try:
        stream, start = regular_open(base, CHECKPOINT_CAP)
        with stream:
            head = stream.read(CHUNK)
            header = HEADER.match(head)
            if not header:
                return None
            generation = int(header[1])
            # Canonical fast lane is ASCII. Non-ASCII legacy goes to full;
            # even a line escaped by JSON remains a valid ASCII canonical row.
            buffer = head[header.end():].decode("ascii")
            digest = hashlib.sha256(head)
            ids, projection, slots = set(), [], []
            offset = header.end()
            decoder = json.JSONDecoder()
            need_record = False

            def more():
                nonlocal buffer
                block = stream.read(CHUNK)
                digest.update(block)
                buffer += block.decode("ascii")
                return bool(block)

            while True:
                if cancelled():
                    return None
                if not buffer and not more():
                    return None
                if buffer[0] == "]":
                    if need_record:
                        return None
                    while len(buffer) < 2 and more():
                        pass
                    if buffer != "]}" or stream.read(1) or not stable(base, stream, start):
                        return None
                    return Witness(generation, start, digest.digest(), frozenset(ids), session, tuple(projection), tuple(slots))
                while True:
                    try:
                        row, end = decoder.raw_decode(buffer)
                        break
                    except ValueError:
                        if len(buffer) > RECORD_CAP or not more():
                            return None
                if (end > RECORD_CAP or not isinstance(row, dict) or not isinstance(row.get("id"), str)
                        or not row["id"] or len(row["id"]) > 128 or row["id"] in ids or len(ids) >= 500
                        or row.get("metadata", {}).get("custodySession") == session):
                    return None
                if projected:
                    projection.append(project_record(row))
                    slots.append((row["id"],offset,end,hashlib.sha256(buffer[:end].encode("ascii")).hexdigest()))
                ids.add(row["id"])
                del row
                offset += end
                buffer = buffer[end:]
                if not buffer and not more():
                    return None
                if buffer[0] == ",":
                    buffer = buffer[1:]
                    offset += 1
                    need_record = True
                elif buffer[0] == "]":
                    need_record = False
                else:
                    return None
    except (OSError, ValueError, TypeError, AttributeError, KeyError, RecursionError):
        return None


def project_record(row):
    def scalar(value, bound):
        if not isinstance(value, str) or len(value) > bound:
            raise ValueError("noncanonical summary field")
        return value
    metadata = row.get("metadata", {})
    state = scalar(row["status"], 24)
    if state not in {"COMPLETE","FAILED","INTERRUPTED","RUNNING"} or (state == "RUNNING" and metadata.get("durableSession") is not True):
        raise ValueError("history requires full repair")
    def head(key):
        value = row.get(key) or {}
        return {"head":scalar(value.get("head", ""), 64)}
    return {"id":scalar(row["id"],128),"repository":scalar(row["repository"],512),
            "kind":scalar(row["kind"],96),"status":state,"metadata":{"durableSession":metadata.get("durableSession") is True},
            "startedAt":scalar(row.get("startedAt",""),50),"undoState":scalar(row.get("undoState","NOT_IMPLEMENTED"),24),
            "before":head("before"),"after":head("after")}


def selected_record_bytes(base, witness, index, expected_id):
    # No full journal goes to a renderer. Selected native preview evidence
    # must use exact slot identity/digest, never projection-as-record.
    try:
        if type(index) is not int or not 0 <= index < len(witness.slots):
            return None
        record_id, offset, length, digest = witness.slots[index]
        if record_id != expected_id or not 0 < length <= RECORD_CAP:
            return None
        stream, state = regular_open(base, CHECKPOINT_CAP)
        with stream:
            if state != witness.file:
                return None
            stream.seek(offset)
            raw = stream.read(length)
            if len(raw) != length or hashlib.sha256(raw).hexdigest() != digest or not stable(base, stream, state):
                return None
        return raw
    except (OSError, ValueError, TypeError, AttributeError):
        return None


def terminal_from_unchanged_checkpoint(base, delta, witness, intent, operation, phase, succeeded, after_head):
    """No full terminal JSON parse. Still stream the unchanged base SHA-256."""
    if witness is None or witness.session != intent.get("session"):
        return False
    try:
        stream, opened = regular_open(base, CHECKPOINT_CAP)
        with stream:
            if (opened != witness.file or hashlib.file_digest(stream, "sha256").digest() != witness.digest
                    or not stable(base, stream, opened)):
                return False
        stream, observed = regular_open(delta, SIDECAR_CAP)
        with stream:
            raw = stream.read(SIDECAR_CAP + 1)
            if len(raw) != observed[2] or not stable(delta, stream, observed):
                return False
        side = json.loads(raw)
        records = side["records"]
        if (side["deltaVersion"] != 1 or type(side["baseGeneration"]) is not int
                or side["baseGeneration"] != witness.generation or not isinstance(records, list)
                or not 0 < len(records) < 48 or operation in witness.ids):
            return False
        ids = set()
        expected, = (row for row in records if row["id"] == operation)
        for row in records:
            if not isinstance(row["id"], str) or not row["id"] or row["id"] in ids:
                return False
            ids.add(row["id"])
        metadata = expected["metadata"]
        wanted = "COMPLETE" if phase == "AFTER" and succeeded else "FAILED"
        return (sum(r.get("metadata", {}).get("custodySession") == intent["session"]
                    and r.get("metadata", {}).get("custodyRequestId") == intent["before"]["requestId"]
                    for r in records) == 1
                and metadata["custodySession"] == intent["session"]
                and metadata["custodyRequestId"] == intent["before"]["requestId"]
                and metadata["durableSession"] is True and expected["kind"] == "CONTROL/PULL"
                and expected["status"] == wanted and expected["repository"] == intent["before"]["repository"]
                and expected["before"]["head"] == intent["head"]
                and expected["after"]["repository"] == intent["before"]["repository"]
                and expected["after"]["head"] == after_head
                and identity(base.lstat()) == opened and identity(delta.lstat()) == observed)
    except (OSError, KeyError, AttributeError, ValueError, TypeError, RecursionError):
        return False
