"""Exact PHONE original challenge-request and lease receipt codec.

No issuer, grant store, service or provider call. A future protected custodian
must admit TLS peer, signed host release, active native seat and current
enrollment/grant/revocation/history atomically before creating a lease. This
module validates wire reference evidence; nothing here authorizes a send.
"""
from dataclasses import dataclass, field
import secrets
import threading
import time

from PhoneCustodianProtocol import (AUDIENCE,ROLES,HEX64,MAX_LEASE,canonical,
    _exact,_verify,_ref,_counter,_sha,_hold)
from PhoneC5ReviewEvidence import ReviewContext,_intent_fields,_private_review_wire
from PhoneCustodianHeadWire import VerifiedEnrollment

ISSUE=AUDIENCE+"/issue-challenge-request.v1"
LEASE=AUDIENCE+"/issued-challenge-receipt.v1"
PHASE="CHALLENGE_ISSUE_REQUEST"
LEASE_FIELDS=frozenset({"schema","audience","operation","consumer","operationId",
    "originalSha256","enrollmentRef","grantRef","grantGeneration","revocationGeneration",
    "historyEpoch","previousHeadSha256","previousSequence","requestSha256",
    "requestNonce","challenge","issuedAt","expiresAt","state"})

@dataclass(frozen=True,slots=True,repr=False)
class IssueContext:
    enrollment_ref:str
    grant_ref:str
    grant_generation:int
    revocation_generation:int
    history_epoch:str
    previous_head:str
    previous_sequence:int
    host_id:str
    host_release_sha256:str
    provider_release_sha256:str
    peer_pid:int
    peer_uid:int
    peer_start_ticks:int
    seat_ref:str
    issued_at:int
    expires_at:int

@dataclass(frozen=True,slots=True,repr=False)
class SignedIssueRequest:
    wire:bytes=field(repr=False)
    signature:bytes=field(repr=False)

def _issue_fields(enrolled,wire,now):
    if type(enrolled) is not VerifiedEnrollment:
        _hold("VERIFIED_ENROLLMENT_REQUIRED")
    q=_intent_fields(wire,now,schema=ISSUE,phase=PHASE,nonce_field="requestNonce")
    p=enrolled.expected
    for k,expected in (("consumer",p.consumer),("enrollmentRef",p.enrollment_ref),
        ("principal",p.principal),("profile",p.profile),("routeSha256",p.route_sha256),
        ("hostId",p.host_id),("hostReleaseSha256",p.host_release_sha256),
        ("providerReleaseSha256",p.provider_release_sha256),("historyEpoch",p.history_epoch),
        ("revocationGeneration",p.revocation_generation)):
        if type(q[k]) is not type(expected) or q[k]!=expected:
            _hold("ISSUE_ENROLLMENT_SCOPE_OR_RELEASE_REFUSED")
    if q["previousSequence"]<enrolled.minimum_sequence or q["expiresAt"]>enrolled.expires_at:
        _hold("ISSUE_FLOOR_OR_EXPIRY_REFUSED")
    return q

def verify_issue_request(enrolled,wire,signature,*,now):
    q=_issue_fields(enrolled,wire,now)
    _verify(enrolled.requester_key,signature,wire,ISSUE)
    return q

def prepare_issue(connector,prepared,original,*,context,enrolled,sign_request,now,binding=None,rows=None):
    """Use actual existing private Identity and Phone original recheck.
    Request nonce is only a request identifier, never the custodian challenge.
    """
    if type(context) is not IssueContext or type(enrolled) is not VerifiedEnrollment:
        _hold("EXACT_ISSUE_CONTEXT_REQUIRED")
    wire=_private_review_wire(connector,prepared,original,context=context,now=now,
        schema=ISSUE,phase=PHASE,nonce_field="requestNonce",nonce=secrets.token_hex(32),binding=binding,rows=rows)
    # Enforce exact enrollment binding before invoking any signer.
    _issue_fields(enrolled,wire,now)
    sig=sign_request(ISSUE.encode("ascii")+b"\x00"+wire)
    q=verify_issue_request(enrolled,wire,sig,now=now)
    # The private source may change while a signer is working. Reuse the exact
    # existing Identity/Phone source recheck, with the original request nonce.
    if _private_review_wire(connector,prepared,original,context=context,now=now,
        schema=ISSUE,phase=PHASE,nonce_field="requestNonce",nonce=q["requestNonce"],binding=binding,rows=rows)!=wire:
        _hold("ISSUE_SOURCE_CHANGED_AFTER_SIGNATURE")
    return SignedIssueRequest(wire,sig)

def lease_wire(query,query_wire,*,challenge,issued_at,expires_at):
    """Pure owner codec; only actual authority may allocate/persist challenge.
    Does not choose nonce, inspect grants, sign, or return an authorization.
    """
    if type(query) is not dict or canonical(query)!=query_wire:
        _hold("LEASE_EXACT_REQUEST_REQUIRED")
    query=_intent_fields(query_wire,issued_at,schema=ISSUE,phase=PHASE,nonce_field="requestNonce")
    if not _ref(challenge,HEX64) or challenge in (query["requestNonce"],query["notificationChallenge"]) or not _counter(issued_at) or not _counter(expires_at) or not query["issuedAt"]<=issued_at<expires_at<=query["expiresAt"] or expires_at-issued_at>MAX_LEASE:
        _hold("LEASE_BOUNDS_REFUSED")
    value={k:query[k] for k in ("operation","consumer","operationId","originalSha256","enrollmentRef","grantRef","grantGeneration","revocationGeneration","historyEpoch","previousHeadSha256","previousSequence","requestNonce")}
    return canonical(dict(value,schema=LEASE,audience=AUDIENCE,requestSha256=_sha(query_wire),
        challenge=challenge,issuedAt=issued_at,expiresAt=expires_at,state="ISSUED_REFERENCE_HOLD"))

@dataclass(frozen=True,slots=True,repr=False)
class ChallengeObservation:
    context:ReviewContext=field(repr=False)
    request_sha256:str
    @property
    def productionAuthority(self):return False
    @property
    def canSend(self):return False
    @property
    def independentChallengeVerified(self):return False

def verify_lease(enrolled,request,wire,signature,*,now):
    """Reference observation only; not enrollment, grant, or live challenge proof."""
    if type(request) is not SignedIssueRequest:
        _hold("EXACT_SIGNED_ISSUE_REQUEST_REQUIRED")
    q=verify_issue_request(enrolled,request.wire,request.signature,now=now)
    value=_exact(wire,LEASE_FIELDS)
    _verify(enrolled.custody_spend_key,signature,wire,LEASE)
    if value["schema"]!=LEASE or value["audience"]!=AUDIENCE or value["state"]!="ISSUED_REFERENCE_HOLD" or value["requestSha256"]!=_sha(request.wire):
        _hold("LEASE_REQUEST_BINDING_REFUSED")
    for k in ("operation","consumer","operationId","originalSha256","enrollmentRef","grantRef","grantGeneration","revocationGeneration","historyEpoch","previousHeadSha256","previousSequence","requestNonce"):
        if type(value[k]) is not type(q[k]) or value[k]!=q[k]:_hold("LEASE_ORIGINAL_BINDING_REFUSED")
    if not _ref(value["challenge"],HEX64) or value["challenge"] in (q["requestNonce"],q["notificationChallenge"]) or not _counter(value["issuedAt"]) or not _counter(value["expiresAt"]) or not q["issuedAt"]<=value["issuedAt"]<=now<value["expiresAt"]<=q["expiresAt"]:
        _hold("LEASE_FRESHNESS_REFUSED")
    context=ReviewContext(enrollment_ref=q["enrollmentRef"],grant_ref=q["grantRef"],grant_generation=q["grantGeneration"],
        revocation_generation=q["revocationGeneration"],history_epoch=q["historyEpoch"],previous_head=q["previousHeadSha256"],
        previous_sequence=q["previousSequence"],challenge=value["challenge"],host_id=q["hostId"],
        host_release_sha256=q["hostReleaseSha256"],provider_release_sha256=q["providerReleaseSha256"],peer_pid=q["peerPid"],
        peer_uid=q["peerUid"],peer_start_ticks=q["peerStartTicks"],seat_ref=q["seatRef"],issued_at=value["issuedAt"],expires_at=value["expiresAt"])
    return ChallengeObservation(context,_sha(request.wire))

class ChallengeIssueExchange:
    """One explicit signed issue attempt via existing pinned TLS stream.
    A missing receipt is HOLD/UNKNOWN; never issue again to infer success.
    Recovery is a separate authenticated original-operation query, not here.
    """
    def __init__(self,enrolled,request,*,now):
        if type(request) is not SignedIssueRequest:
            _hold("EXACT_SIGNED_ISSUE_REQUEST_REQUIRED")
        verify_issue_request(enrolled,request.wire,request.signature,now=now)
        self._enrolled=enrolled
        self._request=request
        self._used=False
        self._lock=threading.Lock()
    def exchange_tls(self,raw,context,*,peer_fingerprint,server_hostname,
                     timeout=5,clock=lambda:int(time.time())):
        from PhoneCustodianTlsWire import PinnedTlsChannel
        with self._lock:
            if self._used:_hold("ISSUE_ATTEMPT_ALREADY_RETIRED_UNKNOWN_HOLD")
            self._used=True
        verify_issue_request(self._enrolled,self._request.wire,self._request.signature,now=clock())
        with PinnedTlsChannel(raw,context,peer_fingerprint=peer_fingerprint,
                              server_side=False,server_hostname=server_hostname,timeout=timeout) as channel:
            channel.send(self._request.wire,self._request.signature)
            wire,sig=channel.receive()
            return verify_lease(self._enrolled,self._request,wire,sig,now=clock())
