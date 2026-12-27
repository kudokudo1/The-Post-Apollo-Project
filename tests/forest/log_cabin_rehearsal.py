"""Log Cabin recovery rehearsal for the disposably seeded B1/B3/B4f journal.

Test helper only: no path opener, issuer, production storage, Leaf mutation,
or permission from a fixture owner string or unkeyed digest. The test host
injects three independently created temporary SQLite connections.
"""
from __future__ import annotations

from dataclasses import dataclass
import hashlib
import json
import os
import re
import sqlite3
import stat as statmod

from session_journal_v0 import ForestSessionJournal, bootstrap_synthetic
from turn_bridge_b3 import bootstrap_attempts_synthetic
from local_terminal_outbox_b4f import (
    ForestLocalTerminalOutboxInspector, OutboxRefusal,
    bootstrap_local_terminal_outbox_synthetic,
)

PUBLIC_OWNER = "forest-log-cabin-public-fixture"
PUBLIC_TREE = "CHERRY"
MAX_SESSIONS = 4
MAX_ROWS = 64
MAX_PAGES = 1024
MAX_SEAL_BYTES = 4096
SEAL_SCHEMA = "forest.log-cabin.public-fixture.v1"
SESSION_ID = re.compile(r"s_[0-9a-f]{32}\Z")
TABLES = (
    ("forest_sessions", "session_id"),
    ("forest_turns", "turn_id"),
    ("forest_attempts_b3", "attempt_id"),
    ("forest_local_terminal_events_b4f", "event_id"),
)


class CabinRefusal(Exception):
    """Static fixture refusal; never include rows or arbitrary paths."""


@dataclass(frozen=True)
class SessionPin:
    session_id: str
    revision: int
    state: str

    def __post_init__(self):
        if (type(self.session_id) is not str or not SESSION_ID.fullmatch(self.session_id)
                or type(self.revision) is not int or not 0 <= self.revision <= MAX_ROWS * 2
                or self.state not in ("OPEN", "PAUSED", "ARCHIVED")):
            raise CabinRefusal("INVALID_FIXTURE_SESSION_PIN")


@dataclass(frozen=True)
class FixtureScope:
    """An exact synthetic scope, not an authorization grant."""
    sessions: tuple[SessionPin, ...]

    def __post_init__(self):
        if (type(self.sessions) is not tuple or not 1 <= len(self.sessions) <= MAX_SESSIONS
                or any(type(pin) is not SessionPin for pin in self.sessions)
                or len({pin.session_id for pin in self.sessions}) != len(self.sessions)):
            raise CabinRefusal("INVALID_FIXTURE_SCOPE")


@dataclass(frozen=True)
class Snapshot:
    digest: str
    row_counts: tuple[int, ...]


@dataclass(frozen=True)
class FixtureSeal:
    scope: FixtureScope
    snapshot: Snapshot
    # The digest is consistency evidence only. It is NOT independent custody,
    # anti-rollback proof, encryption, or authenticated source evidence.


def encode_seal(seal):
    """Bounded public fixture receipt bytes; file custody stays with test host."""
    if type(seal) is not FixtureSeal:
        raise CabinRefusal("FIXTURE_SEAL_REQUIRED")
    return json.dumps({
        "schema": SEAL_SCHEMA,
        "owner": PUBLIC_OWNER, "tree": PUBLIC_TREE,
        "sessions": [[p.session_id,p.revision,p.state] for p in seal.scope.sessions],
        "digest": seal.snapshot.digest, "rowCounts": list(seal.snapshot.row_counts),
    }, sort_keys=True, separators=(",", ":"), ensure_ascii=True).encode("ascii")


def decode_seal(encoded, expected_scope):
    """Read a separate fixture receipt against an independent exact scope pin.

    Neither valid JSON nor a matching digest grants restoration authority.
    """
    if (type(encoded) is not bytes or not 0 < len(encoded) <= MAX_SEAL_BYTES
            or type(expected_scope) is not FixtureScope):
        raise CabinRefusal("INVALID_FIXTURE_SEAL")
    def no_duplicate(pairs):
        result = {}
        for key,value in pairs:
            if key in result:
                raise CabinRefusal("INVALID_FIXTURE_SEAL")
            result[key] = value
        return result
    try:
        raw = json.loads(encoded.decode("ascii"),object_pairs_hook=no_duplicate)
        if (type(raw) is not dict
                or set(raw) != {"schema","owner","tree","sessions","digest","rowCounts"}
                or raw["schema"] != SEAL_SCHEMA or raw["owner"] != PUBLIC_OWNER
                or raw["tree"] != PUBLIC_TREE
                or type(raw["sessions"]) is not list
                or any(type(row) is not list or len(row) != 3 for row in raw["sessions"])
                or type(raw["digest"]) is not str
                or not re.fullmatch(r"[0-9a-f]{64}",raw["digest"])
                or type(raw["rowCounts"]) is not list or len(raw["rowCounts"]) != len(TABLES)
                or any(type(n) is not int or not 0 <= n <= MAX_ROWS for n in raw["rowCounts"])):
            raise CabinRefusal("INVALID_FIXTURE_SEAL")
        scope = FixtureScope(tuple(SessionPin(*row) for row in raw["sessions"]))
        if scope != expected_scope or raw["rowCounts"][0] != len(scope.sessions):
            raise CabinRefusal("FIXTURE_SEAL_SCOPE_CHANGED")
        return FixtureSeal(scope,Snapshot(raw["digest"],tuple(raw["rowCounts"])))
    except (UnicodeError, ValueError, TypeError, RecursionError):
        raise CabinRefusal("INVALID_FIXTURE_SEAL") from None


def _schema(db):
    return db.execute(
        "SELECT type,name,tbl_name,sql FROM sqlite_master "
        "WHERE name NOT LIKE 'sqlite_%' ORDER BY type,name"
    ).fetchall()


def _fixture_schema():
    # Compare to the ORIGINAL bootstrap APIs, not a forked schema.
    db = sqlite3.connect(":memory:")
    try:
        bootstrap_synthetic(db)
        bootstrap_attempts_synthetic(db)
        bootstrap_local_terminal_outbox_synthetic(db)
        return _schema(db)
    finally:
        db.close()


def _private_file_identity(db):
    if type(db) is not sqlite3.Connection or db.in_transaction:
        raise CabinRefusal("IDLE_FIXTURE_CONNECTION_REQUIRED")
    rows = db.execute("PRAGMA database_list").fetchall()
    main = [row for row in rows if row[1] == "main"]
    # SQLite may instantiate its own unnamed TEMP database during sorting.
    # Any other attached source, or a named TEMP file, is outside the fixture.
    if (len(main) != 1 or not main[0][2]
            or any(row[1] != "main" and (row[1] != "temp" or row[2]) for row in rows)):
        raise CabinRefusal("ONE_FILE_FIXTURE_REQUIRED")
    path = main[0][2]
    try:
        # The test host owns this isolated private file; refuse aliases and
        # loose permissions. This is not an anti-TOCTOU sandbox.
        stat = os.lstat(path)
        if (not statmod.S_ISREG(stat.st_mode) or stat.st_uid != os.getuid()
                or stat.st_mode & 0o077 or stat.st_nlink != 1):
            raise CabinRefusal("PRIVATE_FIXTURE_FILE_REQUIRED")
        return stat.st_dev, stat.st_ino
    except OSError:
        raise CabinRefusal("PRIVATE_FIXTURE_FILE_REQUIRED") from None


def _distinct(source, target):
    identities = (_private_file_identity(source), _private_file_identity(target))
    if source is target or identities[0] == identities[1]:
        raise CabinRefusal("DISTINCT_FIXTURE_FILES_REQUIRED")
    return identities


def _audit(db, scope):
    _private_file_identity(db)
    if type(scope) is not FixtureScope:
        raise CabinRefusal("INVALID_FIXTURE_SCOPE")
    if db.execute("PRAGMA foreign_keys").fetchone()[0] != 1:
        raise CabinRefusal("FIXTURE_FOREIGN_KEYS_REQUIRED")

    db.execute("BEGIN")
    try:
        if db.execute("PRAGMA user_version").fetchone()[0] != 1 or _schema(db) != _fixture_schema():
            raise CabinRefusal("FIXTURE_SCHEMA_MISMATCH")
        if db.execute("PRAGMA page_count").fetchone()[0] > MAX_PAGES:
            raise CabinRefusal("FIXTURE_PAGE_LIMIT")
        # BEFORE body access, verify *all* fixture metadata equals the exact
        # selected original sessions; do not silently copy a foreign owner.
        actual = db.execute(
            "SELECT session_id,revision,state,owner_key,tree_key "
            "FROM forest_sessions ORDER BY session_id LIMIT ?", (MAX_SESSIONS + 1,)
        ).fetchall()
        expected = sorted(
            (pin.session_id,pin.revision,pin.state,PUBLIC_OWNER,PUBLIC_TREE)
            for pin in scope.sessions
        )
        if actual != expected:
            raise CabinRefusal("FIXTURE_SCOPE_OR_REVISION_CHANGED")
        counts = tuple(db.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
                       for table, _ in TABLES)
        if any(count > MAX_ROWS for count in counts):
            raise CabinRefusal("FIXTURE_ROW_LIMIT")

        if (db.execute("PRAGMA integrity_check").fetchall() != [("ok",)]
                or db.execute("PRAGMA foreign_key_check").fetchall()):
            raise CabinRefusal("FIXTURE_INTEGRITY_HOLD")

        # Reuse the original B4d/B4f local lineage inspection. It must never
        # turn preserved RESERVED or terminal rows into C5 authority.
        inspector = ForestLocalTerminalOutboxInspector(ForestSessionJournal(db))
        attempts = db.execute("SELECT attempt_id,session_id,status FROM forest_attempts_b3 "
                              "ORDER BY attempt_id").fetchall()
        for aid, sid, status in attempts:
            receipt = inspector.inspect(owner=PUBLIC_OWNER,session_id=sid,attempt_id=aid)
            expected_event = ("LOCAL_EVENT_NOT_OBSERVED" if status == "RESERVED"
                              else "LOCAL_" + status)
            if (receipt["localTerminalEvent"] != expected_event
                    or receipt["forestWriteState"] != "FOREST_" + status
                    or receipt["c5Settlement"] != "UNKNOWN_HOLD"
                    or receipt["safeToRetryInference"] or receipt["productionAuthority"]):
                raise CabinRefusal("FIXTURE_ATTEMPT_LINEAGE_HOLD")

        for pin in scope.sessions:
            ordinals = db.execute("SELECT ordinal FROM forest_turns WHERE session_id=? "
                                  "ORDER BY ordinal", (pin.session_id,)).fetchall()
            if (len(ordinals) > pin.revision
                    or ordinals != [(i,) for i in range(1, len(ordinals) + 1)]):
                raise CabinRefusal("FIXTURE_HISTORY_ORDER_HOLD")

        # The only content digest is bounded fixture data, never emitted rows.
        rows = [(table, db.execute(f"SELECT * FROM {table} ORDER BY {key}").fetchall())
                for table,key in TABLES]
        payload = json.dumps(rows, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        return Snapshot(hashlib.sha256(payload).hexdigest(), counts)
    except (sqlite3.Error, UnicodeError, OutboxRefusal):
        raise CabinRefusal("FIXTURE_AUDIT_HOLD") from None
    finally:
        db.rollback()


def _empty_target(db):
    if db.execute("PRAGMA user_version").fetchone()[0] != 0 or _schema(db):
        raise CabinRefusal("EMPTY_FIXTURE_TARGET_REQUIRED")


def _copy(source, target):
    # Same SQLite online backup mechanism as Trash V2z, no new store,
    # subprocess or broad filesystem copy. Bound retries via progress.
    rounds = 0
    def progress(_status, _remaining, _total):
        nonlocal rounds
        rounds += 1
        if rounds > 128:
            raise CabinRefusal("FIXTURE_BACKUP_BUDGET")
    try:
        source.backup(target, pages=64, progress=progress, sleep=0.005)
    except sqlite3.Error:
        raise CabinRefusal("FIXTURE_BACKUP_HOLD") from None


def seal_cabin(source, cabin, scope):
    """Copy only the explicit, independently seeded synthetic fixture.

    A refused copy is not sealed. Nothing overwrites an occupied cabin.
    """
    identities = _distinct(source,cabin)
    _empty_target(cabin)
    before = _audit(source,scope)
    _copy(source,cabin)
    if (_distinct(source,cabin) != identities or _audit(cabin,scope) != before
            or _audit(source,scope) != before):
        raise CabinRefusal("FIXTURE_SOURCE_CHANGED_DURING_BACKUP")
    return FixtureSeal(scope,before)


def reopen_cabin(cabin, restored, seal):
    """Create a fresh non-destructive rehearsal copy, not a source restore."""
    if type(seal) is not FixtureSeal:
        raise CabinRefusal("FIXTURE_SEAL_REQUIRED")
    identities = _distinct(cabin,restored)
    _empty_target(restored)
    if _audit(cabin,seal.scope) != seal.snapshot:
        raise CabinRefusal("FIXTURE_SEAL_MISMATCH")
    _copy(cabin,restored)
    if (_distinct(cabin,restored) != identities or _audit(restored,seal.scope) != seal.snapshot
            or _audit(cabin,seal.scope) != seal.snapshot):
        raise CabinRefusal("FIXTURE_RECOVERY_MISMATCH")
    return seal.snapshot
