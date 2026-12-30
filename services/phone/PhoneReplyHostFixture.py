"""Disposable PHONE send-grant/transaction integration; never a live owner.

Reuses P1 fixture consent matching, C5b kernel packet identity/private files,
and the actual BlueFerry host reply port. No CLI, DBus, device, real identity,
listener or real recipient; the provider is intentionally hardwired fictional.
The existing protected host must replace fixture consent/provenance, not install
this module. No production grant or IPC trust is implied.
"""
from __future__ import annotations

import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import socket
import sqlite3
import stat
import struct
import sys
import time

from BlueFerryHostReplyPort import OriginalReply, reply_for_trusted_host
from TrustedPhoneGrantFixture import (
    HostVerifiedPhoneContext, TrustedPhoneGrantFixture, SCHEMA as GRANT_SCHEMA,
)

# Exact existing Connections CI primitive, for the isolated fixture only.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "connections/experiments"))
from C5bTasksDurableConsentHost import protected_file, process_start_ticks, C5a
sys.path.pop(0)

PROFILE = "123e4567-e89b-42d3-a456-426614174000"
PRINCIPAL = "fictional-principal"
LINE = "fictional-line-001"
SESSION = "fictional-session"
OWNER = ":1.99"
RECIPIENT = "fixture@example.invalid"
KEY = "address:email:" + RECIPIENT
THREAD = PROFILE + ":" + KEY
CONTEXT = "fixture-context-001"
OPERATION = "messages.send"
MARKER = "PHONE_REPLY_DISPOSABLE_NO_REAL_AUTHORITY"
MAX_WIRE = 16384
REF = re.compile(r"[a-f0-9]{32}\Z")

class InertReplyProvider:
    """No network APIs or real recipients can enter this provider."""
    def __init__(self):
        self.calls = []
        self.outcome = "accepted"
    def owner(self):
        return OWNER
    def status(self, owner):
        if owner != OWNER: raise ValueError("fixture owner mismatch")
        return dict(api_version=2, daemon=True, map=True, pbap=False, phone_profile_id=PROFILE)
    def threads(self, owner):
        if owner != OWNER: raise ValueError("fixture owner mismatch")
        return [dict(key=KEY, name="Fictional", is_group=False, reply_ready=True,
            unread=False, messages_truncated=False, messages=[], recipients=[RECIPIENT])]
    def send_direct(self, owner, recipient, body):
        if (owner,recipient) != (OWNER,RECIPIENT): raise ValueError("fixture only")
        self.calls.append((owner,recipient,body))
        if self.outcome != "accepted": raise TimeoutError("fictional lost outcome")
        return "/org/bluez/obex/transfer1"

def _private_root(root):
    if not isinstance(root, Path) or root.parent != Path("/tmp") or not re.fullmatch(
            r"postapollo-phone-reply-[A-Za-z0-9_-]{8,48}", root.name):
        raise ValueError("disposable root required")
    st, marker = root.lstat(), root / ".reply-fixture"
    mt = marker.lstat()
    if (not stat.S_ISDIR(st.st_mode) or st.st_uid != os.getuid()
            or stat.S_IMODE(st.st_mode) != 0o700 or not stat.S_ISREG(mt.st_mode)
            or mt.st_uid != os.getuid() or mt.st_nlink != 1
            or stat.S_IMODE(mt.st_mode) != 0o600 or marker.read_text() != MARKER):
        raise ValueError("disposable root required")

def _fingerprint(original):
    # Exact original commitment; no plaintext body or recipient in durable
    # status/audit store. Never reconstruct or retry a lost original.
    return hashlib.sha256(json.dumps([original.operation_id, original.profile,
        original.line, original.conversation, original.recipient, original.body],
        ensure_ascii=False,separators=(",",":")).encode()).hexdigest()

class ReplyHostFixture:
    def __init__(self, root, *, clock=None):
        _private_root(root)
        self.clock = clock or (lambda: int(time.monotonic()))
        self.session_expiry = self.clock() + 900
        self.source = InertReplyProvider()
        self.grants = TrustedPhoneGrantFixture(resolve_session=self.resolve, clock=self.clock)
        self._grant = None
        self._prepared = {}
        self._lock = protected_file(root / ".reply.lock")
        try:
            fcntl.flock(self._lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            os.close(protected_file(root / "reply.sqlite3"))
            self.db = sqlite3.connect(root / "reply.sqlite3", isolation_level=None)
            self.db.execute("PRAGMA journal_mode=DELETE")
            self.db.execute("PRAGMA synchronous=FULL")
            self.db.execute("PRAGMA trusted_schema=OFF")
            self.db.executescript("""
                CREATE TABLE IF NOT EXISTS epoch (singleton INTEGER PRIMARY KEY CHECK(singleton=1), value INTEGER NOT NULL);
                INSERT OR IGNORE INTO epoch VALUES (1,0);
                CREATE TABLE IF NOT EXISTS original (
                    id TEXT PRIMARY KEY, generation INTEGER NOT NULL,
                    fingerprint TEXT NOT NULL, state TEXT NOT NULL);
                """)
            # Lost pre-dispatch staged text is never retried. A durable provider
            # reservation from a prior host is permanently held as unknown.
            self.db.execute("BEGIN IMMEDIATE")
            self.db.execute("UPDATE epoch SET value=value+1 WHERE singleton=1")
            self.db.execute("UPDATE original SET state='UNKNOWN' WHERE state='RESERVED'")
            self.db.execute("UPDATE original SET state='REFUSED_BEFORE_DISPATCH' WHERE state='PREPARED'")
            self.db.execute("COMMIT")
        except BaseException:
            os.close(self._lock)
            raise
    def close(self):
        self.db.close()
        os.close(self._lock)
    def resolve(self, session, now):
        if session != SESSION or now >= self.session_expiry: return None
        return HostVerifiedPhoneContext(PRINCIPAL, SESSION, self.session_expiry, ())
    def generation(self):
        return self.db.execute("SELECT value FROM epoch WHERE singleton=1").fetchone()[0]
    def grant_fixture(self, operation, *, confirmed):
        """Harness-only reviewer event, not an IPC operation or production grant."""
        if confirmed is not True or operation not in ("messages.read", OPERATION): return False
        self.revoke_fixture()
        g = self.generation()
        grant = "fixture-grant-" + str(g)
        now = self.clock()
        self.grants.seed_fixture_grant(grant_id=grant, principal_id=PRINCIPAL,
            device_id=PROFILE,line_id=LINE,owner_kind="PERSONAL",organization_id=None,
            operations=[operation],issued_at=now,expires_at=min(now+300,self.session_expiry))
        self._grant = (grant,g)
        return True
    def revoke_fixture(self):
        if self._grant: self.grants.revoke_fixture_grant(self._grant[0])
        self._grant = None
        self.db.execute("BEGIN IMMEDIATE")
        self.db.execute("UPDATE epoch SET value=value+1 WHERE singleton=1")
        self.db.execute("UPDATE original SET state='REFUSED_BEFORE_DISPATCH' WHERE state='PREPARED'")
        self.db.execute("COMMIT")
        self._prepared.clear()
    def _eligible(self):
        return bool(self._grant and self._grant[1] == self.generation()
            and self.grants.check(dict(schema=GRANT_SCHEMA,sessionRef=SESSION,
                deviceId=PROFILE,lineId=LINE,ownerKind="PERSONAL",organizationId=None,
                operation=OPERATION))["state"] == "MATCHED_FIXTURE_ONLY")
    def _held(self):
        return self.db.execute("SELECT 1 FROM original WHERE state IN ('PREPARED','RESERVED','UNKNOWN') LIMIT 1").fetchone() is not None
    def status(self):
        return {"state":"FIXTURE_SEND_READY" if self._eligible() and not self._held()
                else "HOLD" if self._held() else "AUTHORIZATION_REQUIRED",
                "productionAuthorized":False}
    def prepare(self, context, conversation, body):
        if not self._eligible() or self._held():
            return {"state":"HOLD" if self._held() else "AUTHORIZATION_REQUIRED"}
        if (context != CONTEXT or conversation != THREAD or type(body) is not str
                or not body.strip() or len(body.encode("utf-8")) > 4096
                or any(ord(c) < 32 and c not in "\n\t\r" or ord(c)==127 for c in body)):
            return {"state":"REFUSED_BEFORE_DISPATCH"}
        if self.db.execute("SELECT count(*) FROM original").fetchone()[0]>=256:
            return {"state":"HOLD"}
        original=OriginalReply(secrets.token_hex(16),PROFILE,LINE,THREAD,RECIPIENT,body)
        self.db.execute("INSERT INTO original VALUES (?,?,?,'PREPARED')",
            (original.operation_id,self.generation(),_fingerprint(original)))
        self._prepared[original.operation_id]=original
        return {"state":"PREPARED","operationId":original.operation_id,"generation":self.generation()}
    def query(self, operation_id):
        if type(operation_id) is not str or not REF.fullmatch(operation_id):
            return {"state":"REFUSED"}
        row=self.db.execute("SELECT generation,state FROM original WHERE id=?",(operation_id,)).fetchone()
        return {"state":"NOT_FOUND"} if row is None else {
            "state":row[1], "operationId":operation_id,"generation":row[0]}
    def dispatch(self, operation_id):
        current=self.query(operation_id)
        if current["state"] != "PREPARED": return current
        original=self._prepared.pop(operation_id,None)
        generation=current["generation"]
        def guard(op, request, owner):
            return (op==OPERATION and original is not None and request==original
                and owner==OWNER and generation==self.generation() and self._eligible())
        def reserve(op, request, owner):
            if not guard(op,request,owner): return False
            return self.db.execute("""UPDATE original SET state='RESERVED'
                WHERE id=? AND generation=? AND fingerprint=? AND state='PREPARED'""",
                (operation_id,generation,_fingerprint(request))).rowcount==1
        def finish(op, request, owner, state):
            return (state in ("PROVIDER_ACCEPTED","UNKNOWN")
                and request==original and owner==OWNER
                and self.db.execute("""UPDATE original SET state=? WHERE id=?
                AND generation=? AND fingerprint=? AND state='RESERVED'""",
                (state,operation_id,generation,_fingerprint(request))).rowcount==1)
        if original is not None and guard(OPERATION,original,OWNER):
            reply_for_trusted_host(original,source=self.source,guard=guard,reserve=reserve,finish=finish)
        # Never claim non-delivery after a reservation, even if finish failed.
        self.db.execute("UPDATE original SET state='UNKNOWN' WHERE id=? AND state='RESERVED'",(operation_id,))
        self.db.execute("UPDATE original SET state='REFUSED_BEFORE_DISPATCH' WHERE id=? AND state='PREPARED'",(operation_id,))
        return self.query(operation_id)
    def request(self, frame):
        if type(frame) is not dict: return {"state":"REFUSED"}
        op=frame.get("op")
        if op=="status" and set(frame)=={"op"}: return self.status()
        if op=="prepare" and set(frame)=={"op","context","conversation","body"}:
            return self.prepare(frame["context"],frame["conversation"],frame["body"])
        if op in ("dispatch","query") and set(frame)=={"op","operationId"}:
            return self.dispatch(frame["operationId"]) if op=="dispatch" else self.query(frame["operationId"])
        return {"state":"REFUSED"}

def serve_packet(host, sock, bound_peer):
    """One actual private socket packet; explicit pre-bound PID/UID/GID/start.
    No listener, no arbitrary file/socket path, no IPC grant mutation.
    Caller serializes request/consent/revoke in this fixture host loop.
    """
    size=struct.calcsize("3i")
    raw, anc, flags,_=sock.recvmsg(MAX_WIRE+1,socket.CMSG_SPACE(size))
    creds=[struct.unpack("3i",p) for l,k,p in anc if l==socket.SOL_SOCKET
        and k==socket.SCM_CREDENTIALS and len(p)==size]
    response={"state":"CALLER_REFUSED"}
    if (not flags & (socket.MSG_TRUNC|socket.MSG_CTRUNC) and len(raw)<=MAX_WIRE
            and len(creds)==1 and creds[0]==bound_peer[:3]
            and process_start_ticks(creds[0][0])==bound_peer[3]):
        try: response=host.request(json.loads(raw.decode("utf-8"), object_pairs_hook=C5a.unique_pairs,
                parse_constant=lambda _: (_ for _ in ()).throw(ValueError("nonfinite"))))
        except Exception: response={"state":"REFUSED"}
    sock.send(json.dumps(response,separators=(",",":")).encode())
