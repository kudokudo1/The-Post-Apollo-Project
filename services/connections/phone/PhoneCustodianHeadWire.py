"""Host-private C3e PHONE current-head query; no issuer, grant or provider IO.

The two parties authenticate exact wire bytes against separately supplied
enrollment pins. A valid response is a cryptographic observation, not evidence
that a caller-installed pin is independently administered or a live send grant.
"""
from dataclasses import dataclass, field
import array
import os
import secrets
import socket
import time
import threading

from PhoneCustodianProtocol import (AUDIENCE, ENROLLMENT, ENROLL_FIELDS,
    ROLE_NAMES, HEX32, HEX64, REF, MAX_LEASE,
    canonical, _exact, _ref, _counter, _verify, _sha, _hold)

from BlueFerrySocialProjection import PROFILE

QUERY = AUDIENCE + "/current-head-query.v1"
QUERY_CONTINUITY = AUDIENCE + "/current-head-continuity-query.v1"
RECEIPT = AUDIENCE + "/current-head-receipt.v1"
SOCIAL = "social-phone"
NOTIFICATIONS = "notifications-phone"
SCOPES = (SOCIAL, NOTIFICATIONS)
QUERY_FIELDS = frozenset({"schema","audience","consumer","enrollmentRef",
    "historyEpoch","minimumSequence","knownHeadSha256","knownSequence",
    "revocationGeneration","nonce","issuedAt","expiresAt"})
RECEIPT_FIELDS = frozenset({"schema","audience","consumer","enrollmentRef",
    "historyEpoch","revocationGeneration","querySha256","nonce",
    "headSha256","sequence","issuedAt","expiresAt","state"})
PACKET_FIELDS = frozenset({"wire","signature"})
MAX_PACKET = 16384
MAX_TIMEOUT = 5

@dataclass(frozen=True, slots=True, repr=False)
class ExpectedEnrollment:
    """Supplied by the future protected host, never from a peer packet or QML.
    This type alone is NOT proof of operator-approved independent custody.
    """
    root_public: bytes = field(repr=False)
    root_fingerprint: str
    enrollment_ref: str
    principal: str
    profile: str
    route_sha256: str
    host_id: str
    host_release_sha256: str
    provider_release_sha256: str
    history_epoch: str
    revocation_generation: int
    minimum_sequence: int
    consumer: str

@dataclass(frozen=True, slots=True, repr=False)
class VerifiedEnrollment:
    expected: ExpectedEnrollment = field(repr=False)
    requester_key: bytes = field(repr=False)
    history_key: bytes = field(repr=False)
    custody_spend_key: bytes = field(repr=False)
    minimum_sequence: int
    expires_at: int

def verify_enrollment(pin, wire, signature, *, now):
    if type(pin) is not ExpectedEnrollment or type(pin.root_public) is not bytes or len(pin.root_public)!=32 or not _ref(pin.root_fingerprint,HEX64) or _sha(pin.root_public)!=pin.root_fingerprint:
        _hold("EXTERNAL_ROOT_PIN_REQUIRED")
    if pin.consumer not in SCOPES or not _counter(pin.minimum_sequence) or not _counter(pin.revocation_generation) or not _counter(now):
        _hold("EXPECTED_ENROLLMENT_REFUSED")
    e=_exact(wire,ENROLL_FIELDS)
    _verify(pin.root_public,signature,wire,ENROLLMENT)
    for key,expected,pattern in (
        ("enrollmentRef",pin.enrollment_ref,HEX32),("principal",pin.principal,REF),
        ("profile",pin.profile,PROFILE),("routeSha256",pin.route_sha256,HEX64),
        ("hostId",pin.host_id,REF),("hostReleaseSha256",pin.host_release_sha256,HEX64),
        ("providerReleaseSha256",pin.provider_release_sha256,HEX64),
        ("historyEpoch",pin.history_epoch,HEX32)):
        if not _ref(expected,pattern) or e[key]!=expected:
            _hold("EXACT_ENROLLMENT_BINDING_REQUIRED")
    if e["schema"]!=ENROLLMENT or e["audience"]!=AUDIENCE or type(e["revocationGeneration"]) is not int or e["revocationGeneration"]!=pin.revocation_generation or not _counter(e["minimumSequence"]) or not _counter(e["expiresAt"]) or e["expiresAt"]<=now:
        _hold("ENROLLMENT_DOMAIN_GENERATION_OR_EXPIRY")
    scopes=e["consumers"]
    if type(scopes) is not list or not scopes or any(type(x) is not str or x not in SCOPES for x in scopes) or len(set(scopes))!=len(scopes) or pin.consumer not in scopes:
        _hold("ENROLLMENT_SCOPE_REFUSED")
    keys=e["rolePublicKeys"]
    if type(keys) is not dict or set(keys)!=set(ROLE_NAMES) or not all(_ref(v,HEX64) for v in keys.values()):
        _hold("DISTINCT_ROLE_KEYS_REQUIRED")
    keys={k:bytes.fromhex(v) for k,v in keys.items()}
    if len(set(keys.values())|{pin.root_public})!=len(ROLE_NAMES)+1:
        _hold("ROLE_KEY_ALIAS_REFUSED")
    return VerifiedEnrollment(pin,keys["requester"],keys["current-history"],keys["custody-spend"],max(pin.minimum_sequence,e["minimumSequence"]),e["expiresAt"])

def _query_fields(enrolled, wire, now):
    if type(enrolled) is not VerifiedEnrollment:
        _hold("VERIFIED_ENROLLMENT_REQUIRED")
    q=_exact(wire,QUERY_FIELDS)
    p=enrolled.expected
    if q["schema"] not in (QUERY,QUERY_CONTINUITY) or q["audience"]!=AUDIENCE or q["consumer"]!=p.consumer or q["enrollmentRef"]!=p.enrollment_ref or q["historyEpoch"]!=p.history_epoch or type(q["revocationGeneration"]) is not int or q["revocationGeneration"]!=p.revocation_generation:
        _hold("QUERY_ENROLLMENT_OR_SCOPE_CHANGED")
    if not _counter(q["minimumSequence"]) or q["minimumSequence"]<enrolled.minimum_sequence or not _counter(q["knownSequence"]) or q["knownSequence"]<q["minimumSequence"] or not _ref(q["knownHeadSha256"],HEX64) or not _ref(q["nonce"],HEX64):
        _hold("QUERY_FLOOR_REFUSED")
    if not _counter(now) or not _counter(q["issuedAt"]) or not _counter(q["expiresAt"]) or not q["issuedAt"]<=now<q["expiresAt"]<=enrolled.expires_at or q["expiresAt"]-q["issuedAt"]>MAX_LEASE:
        _hold("QUERY_LEASE_REFUSED")
    return q

def _query(enrolled,wire,signature,now):
    q=_query_fields(enrolled,wire,now)
    _verify(enrolled.requester_key,signature,wire,q["schema"])
    return q

def packet(wire, signature):
    if type(wire) is not bytes or not wire or type(signature) is not bytes or len(signature)!=64:
        _hold("PACKET_SIGNATURE_REQUIRED")
    return canonical({"wire":wire.hex(),"signature":signature.hex()})

def unpack(data):
    v=_exact(data,PACKET_FIELDS)
    try:
        if type(v["wire"]) is not str or type(v["signature"]) is not str:
            _hold("PACKET_BYTES_REQUIRED")
        wire=bytes.fromhex(v["wire"]);sig=bytes.fromhex(v["signature"])
        if wire.hex()!=v["wire"] or sig.hex()!=v["signature"] or not wire or len(sig)!=64:
            _hold("PACKET_CANONICAL_HEX_REQUIRED")
        return wire,sig
    except ValueError:
        _hold("PACKET_BYTES_REFUSED")

def receive_packet(sock):
    """Single exact datagram. Close imported rights before all refusal paths."""
    if type(sock) is not socket.socket or sock.family!=socket.AF_UNIX or (sock.type&15)!=socket.SOCK_SEQPACKET or sock.gettimeout() is None or not 0<sock.gettimeout()<=MAX_TIMEOUT:
        _hold("BOUNDED_PRIVATE_SEQPACKET_REQUIRED")
    try:
        data,anc,flags,_=sock.recvmsg(MAX_PACKET+1,socket.CMSG_SPACE(256),getattr(socket,"MSG_CMSG_CLOEXEC",0))
    except OSError:
        _hold("NO_ACK_UNKNOWN_HOLD")
    for level,kind,payload in anc:
        if level==socket.SOL_SOCKET and kind==socket.SCM_RIGHTS:
            fds=array.array("i");fds.frombytes(payload[:len(payload)-len(payload)%fds.itemsize])
            for fd in fds:
                try: os.close(fd)
                except OSError: pass
    if not data or flags&(socket.MSG_TRUNC|socket.MSG_CTRUNC) or anc or len(data)>MAX_PACKET:
        _hold("INCOMPLETE_OR_UNEXPECTED_ACK_UNKNOWN_HOLD")
    return unpack(data)

class CurrentHeadQuery:
    """One attempt only; transport failures and rejected replies remain HOLD.
    The caller must independently own the previously observed head/floor.
    """
    def __init__(self,enrolled,*,known_head,known_sequence,sign_request,now,require_continuity=False):
        if type(enrolled) is not VerifiedEnrollment or not _counter(now) or type(require_continuity) is not bool:
            _hold("VERIFIED_ENROLLMENT_REQUIRED")
        self.enrolled=enrolled
        p=enrolled.expected
        schema=QUERY_CONTINUITY if require_continuity else QUERY
        self.wire=canonical(dict(schema=schema,audience=AUDIENCE,consumer=p.consumer,
            enrollmentRef=p.enrollment_ref,historyEpoch=p.history_epoch,
            minimumSequence=enrolled.minimum_sequence,knownHeadSha256=known_head,
            knownSequence=known_sequence,revocationGeneration=p.revocation_generation,
            nonce=secrets.token_hex(32),issuedAt=now,expiresAt=min(now+MAX_LEASE,enrolled.expires_at)))
        _query_fields(enrolled,self.wire,now)
        self.signature=sign_request(schema.encode("ascii")+b"\x00"+self.wire)
        _query(enrolled,self.wire,self.signature,now)
        self._used=False
        self._attempt_lock=threading.Lock()
    def _claim(self):
        with self._attempt_lock:
            if self._used:
                _hold("QUERY_ALREADY_RETIRED")
            self._used=True
    def accept(self,response_wire,response_signature,*,now,require_continuity=None):
        self._claim()
        return self._response(response_wire,response_signature,now,require_continuity)
    def _signed_policy(self,require_continuity,now):
        signed_policy=_query(self.enrolled,self.wire,self.signature,now)["schema"]==QUERY_CONTINUITY
        if require_continuity is not None and (type(require_continuity) is not bool or require_continuity!=signed_policy):
            _hold("SIGNED_CONTINUITY_POLICY_MISMATCH")
        return signed_policy

    def _response(self,wire,signature,now,require_continuity):
        if self._signed_policy(require_continuity,now):
            from PhoneCustodianContinuity import verify_continuity
            return verify_continuity(self,wire,signature,now=now)
        return self._verify(wire,signature,now)

    def _verify(self,response_wire,response_signature,now):
        q=_query(self.enrolled,self.wire,self.signature,now)
        r=_exact(response_wire,RECEIPT_FIELDS)
        _verify(self.enrolled.history_key,response_signature,response_wire,RECEIPT)
        if r["schema"]!=RECEIPT or r["audience"]!=AUDIENCE or r["state"]!="CURRENT_HEAD_OBSERVATION" or r["querySha256"]!=_sha(self.wire):
            _hold("RECEIPT_QUERY_BINDING_REFUSED")
        for k in ("consumer","enrollmentRef","historyEpoch","revocationGeneration","nonce"):
            if type(r[k]) is not type(q[k]) or r[k]!=q[k]:
                _hold("RECEIPT_ENROLLMENT_OR_SCOPE_CHANGED")
        if not _counter(r["issuedAt"]) or not _counter(r["expiresAt"]) or not q["issuedAt"]<=r["issuedAt"]<=now<r["expiresAt"]<=q["expiresAt"]:
            _hold("RECEIPT_LEASE_REFUSED")
        if not _counter(r["sequence"]) or r["sequence"]<q["knownSequence"] or not _ref(r["headSha256"],HEX64):
            _hold("STALE_HISTORY_REFUSED")
        if r["sequence"]==q["knownSequence"] and r["headSha256"]!=q["knownHeadSha256"]:
            _hold("FORKED_HISTORY_REFUSED")
        if r["sequence"]>q["knownSequence"] and r["headSha256"]==q["knownHeadSha256"]:
            _hold("INVALID_ADVANCED_HEAD")
        return {"state":"SIGNED_HEAD_OBSERVATION_HOLD" if r["sequence"]==q["knownSequence"] else "SIGNED_ADVANCE_CONTINUITY_REQUIRED_HOLD",
            "headSha256":r["headSha256"],"sequence":r["sequence"],
            "productionAuthority":False,"canSend":False,"independentCustodianVerified":False,
            "independentCurrentHistoryVerified":False,"safeToRetry":False}
    def exchange(self,sock,*,clock=lambda:int(time.time()),require_continuity=None):
        self._claim()
        # check before any traffic; actual native fixture has an anonymous pair.
        if type(sock) is not socket.socket or sock.family!=socket.AF_UNIX or (sock.type&15)!=socket.SOCK_SEQPACKET or sock.gettimeout() is None or not 0<sock.gettimeout()<=MAX_TIMEOUT:
            _hold("BOUNDED_PRIVATE_SEQPACKET_REQUIRED")
        self._signed_policy(require_continuity,clock())
        request=packet(self.wire,self.signature)
        try:
            if sock.send(request)!=len(request):
                _hold("PARTIAL_QUERY_UNKNOWN_HOLD")
        except OSError:
            _hold("SEND_OUTCOME_UNKNOWN_HOLD")
        wire,sig=receive_packet(sock)
        return self._response(wire,sig,clock(),require_continuity)

    def exchange_tls(self,raw,context,*,peer_fingerprint,server_hostname,
                     timeout=MAX_TIMEOUT,clock=lambda:int(time.time()),require_continuity=None):
        """Same signed query over one bounded mutually authenticated stream.
        The owner supplies a connected socket and independently configured TLS
        context, expected hostname and peer certificate pin. No endpoint lookup.
        """
        from PhoneCustodianTlsWire import PinnedTlsChannel
        self._claim()
        self._signed_policy(require_continuity,clock())
        with PinnedTlsChannel(raw,context,peer_fingerprint=peer_fingerprint,
                              server_side=False,server_hostname=server_hostname,
                              timeout=timeout) as channel:
            channel.send(self.wire,self.signature)
            wire,sig=channel.receive()
            return self._response(wire,sig,clock(),require_continuity)


def verify_current_head_query(enrolled,wire,signature,*,now):
    """Future custodian receive-side admission; read-only, not a consent spend."""
    return _query(enrolled,wire,signature,now)

def current_head_receipt(query, query_wire, *, head, sequence, now):
    """Canonical receipt bytes only. Future independent owner signs and owns
    head provenance. This helper cannot create any key, lease or permission."""
    if query!=_exact(query_wire,QUERY_FIELDS) or not _counter(now) or not query["issuedAt"]<=now<query["expiresAt"] or not _counter(sequence) or not _ref(head,HEX64):
        _hold("RECEIPT_INPUT_REFUSED")
    return canonical(dict(schema=RECEIPT,audience=AUDIENCE,consumer=query["consumer"],
        enrollmentRef=query["enrollmentRef"],historyEpoch=query["historyEpoch"],
        revocationGeneration=query["revocationGeneration"],nonce=query["nonce"],
        querySha256=_sha(query_wire),headSha256=head,sequence=sequence,
        issuedAt=now,expiresAt=query["expiresAt"],state="CURRENT_HEAD_OBSERVATION"))
