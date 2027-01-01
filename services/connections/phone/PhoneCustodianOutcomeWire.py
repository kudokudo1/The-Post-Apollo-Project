"""Exact authenticated PHONE original-outcome reference query. Read only.

A custodian spending a challenge does not prove BlueFerry accepted/delivered
a message. Every result remains HOLD and forbids automatic retry. Historical
originals are not re-issued, and revoked enrollment recovery requires a
separately authenticated successor authority, not a local bypass.
"""
from dataclasses import dataclass,field
import secrets
import threading
import time

from desktop_host_lifecycle_v0 import DesktopHostLifecycle
from PhoneCustodianProtocol import (AUDIENCE,ROLE_RECORD,ROLES,SPEND_FIELDS,
    HEX64,REF,MAX_LEASE,canonical,_exact,_verify,_ref,_counter,_sha,_hold)
from PhoneCustodianHeadWire import VerifiedEnrollment,packet,unpack
from PhoneCustodianChallengeWire import (SignedIssueRequest,verify_issue_request,verify_lease,
    ISSUE,PHASE)
from PhoneC5ReviewEvidence import _intent

QUERY=AUDIENCE+"/original-outcome-query.v1"
RECEIPT=AUDIENCE+"/original-outcome-receipt.v1"
MATCH_FIELDS=frozenset({"consumer","operationId","originalSha256","enrollmentRef","grantRef",
    "grantGeneration","revocationGeneration","historyEpoch"})
QUERY_FIELDS=MATCH_FIELDS|{"schema","audience","operation","principal","sessionRef","hostId",
    "hostReleaseSha256","peerPid","peerUid","peerStartTicks","seatRef",
    "originalRequestSha256","reviewSha256","queryNonce","issuedAt","expiresAt"}
RECEIPT_FIELDS=MATCH_FIELDS|{"schema","audience","querySha256","queryNonce","originalRequestSha256",
    "reviewSha256","state","lease","spend","issuedAt","expiresAt"}
UNKNOWN="UNKNOWN_REFERENCE_HOLD"
ISSUED="ISSUED_REFERENCE_HOLD"
SPENT="SPENT_REFERENCE_HOLD"

@dataclass(frozen=True,slots=True,repr=False)
class RecoveryContext:
    host_id:str
    host_release_sha256:str
    peer_pid:int
    peer_uid:int
    peer_start_ticks:int
    seat_ref:str
    issued_at:int
    expires_at:int

@dataclass(frozen=True,slots=True,repr=False)
class SignedOutcomeRequest:
    wire:bytes=field(repr=False)
    signature:bytes=field(repr=False)

def _historical_original(enrolled,original):
    if type(enrolled) is not VerifiedEnrollment or type(original) is not SignedIssueRequest:
        _hold("EXACT_HISTORICAL_ORIGINAL_REQUIRED")
    # The original request is no longer an issue request. Verify signature and
    # its original bounded lease at its own signed issue time, while maintaining
    # the exact currently enrolled scope/generation. No stale reactivation.
    from PhoneC5ReviewEvidence import INTENT_FIELDS
    raw=_exact(original.wire,(INTENT_FIELDS-{"challenge"})|{"requestNonce"})
    return verify_issue_request(enrolled,original.wire,original.signature,now=raw["issuedAt"])

def _outcome_fields(enrolled,original,wire,now):
    old=_historical_original(enrolled,original)
    q=_exact(wire,QUERY_FIELDS)
    if q["schema"]!=QUERY or q["audience"]!=AUDIENCE or q["operation"]!="messages.send" or q["originalRequestSha256"]!=_sha(original.wire):
        _hold("OUTCOME_REQUEST_BINDING_REFUSED")
    for k in MATCH_FIELDS|{"principal","hostId","hostReleaseSha256"}:
        if type(q[k]) is not type(old[k]) or q[k]!=old[k]:
            _hold("OUTCOME_ORIGINAL_SCOPE_OR_RELEASE_CHANGED")
    if not _ref(q["sessionRef"],REF) or not _ref(q["seatRef"],REF) or any(not _counter(q[k]) for k in ("peerPid","peerUid","peerStartTicks","issuedAt","expiresAt")):
        _hold("OUTCOME_CURRENT_PEER_CONTEXT_REQUIRED")
    if not _ref(q["queryNonce"],HEX64) or q["queryNonce"] in (old["requestNonce"],old["notificationChallenge"]) or (q["reviewSha256"] is not None and not _ref(q["reviewSha256"],HEX64)):
        _hold("OUTCOME_QUERY_NONCE_OR_REVIEW_REFUSED")
    if not _counter(now) or not q["issuedAt"]<=now<q["expiresAt"]<=enrolled.expires_at or q["expiresAt"]-q["issuedAt"]>MAX_LEASE:
        _hold("OUTCOME_CURRENT_LEASE_REFUSED")
    return q

def verify_outcome_query(enrolled,original,wire,signature,*,now):
    q=_outcome_fields(enrolled,original,wire,now)
    _verify(enrolled.requester_key,signature,wire,QUERY)
    return q

def prepare_outcome_query(identity_host,enrolled,original,*,context,review_sha256,sign_request,now):
    """Use actual current canonical Identity, not the old provider route.
    A new login can recover a same-enrollment original. The installed authority
    must authenticate the current peer/seat via native C4b separately.
    """
    if type(identity_host) is not DesktopHostLifecycle or type(context) is not RecoveryContext:
        _hold("OUTCOME_ACTUAL_IDENTITY_REQUIRED")
    old=_historical_original(enrolled,original)
    identity=identity_host.private_connections_identity()
    if identity is None or identity.principal_ref!=old["principal"] or not _counter(context.expires_at) or context.expires_at>identity.expires_at:
        _hold("OUTCOME_CURRENT_IDENTITY_REQUIRED")
    val={k:old[k] for k in MATCH_FIELDS}
    wire=canonical(dict(val,schema=QUERY,audience=AUDIENCE,operation="messages.send",principal=identity.principal_ref,
        sessionRef=identity.session_ref,hostId=context.host_id,hostReleaseSha256=context.host_release_sha256,
        peerPid=context.peer_pid,peerUid=context.peer_uid,peerStartTicks=context.peer_start_ticks,seatRef=context.seat_ref,
        originalRequestSha256=_sha(original.wire),reviewSha256=review_sha256,queryNonce=secrets.token_hex(32),
        issuedAt=context.issued_at,expiresAt=context.expires_at))
    _outcome_fields(enrolled,original,wire,now)
    sig=sign_request(QUERY.encode("ascii")+b"\x00"+wire)
    verify_outcome_query(enrolled,original,wire,sig,now=now)
    if not identity_host.connections_identity_is_current(identity):
        _hold("OUTCOME_CURRENT_IDENTITY_CHANGED")
    return SignedOutcomeRequest(wire,sig)

def _item(signed):
    if signed is None:return None
    if type(signed) not in (tuple,list) or len(signed)!=2:_hold("OUTCOME_SIGNED_ITEM_REQUIRED")
    return _exact(packet(*signed),frozenset({"wire","signature"}))

def outcome_receipt_wire(query,query_wire,*,state,lease=None,spend=None,now):
    """Pure owner codec, never reads storage, selects state or signs."""
    if type(query) is not dict or canonical(query)!=query_wire or set(query)!=QUERY_FIELDS or state not in (UNKNOWN,ISSUED,SPENT):
        _hold("OUTCOME_EXACT_QUERY_REQUIRED")
    if (not _counter(now) or not query["issuedAt"]<=now<query["expiresAt"] or
        (state==UNKNOWN and (lease is not None or spend is not None)) or (state==ISSUED and (lease is None or spend is not None)) or (state==SPENT and (lease is None or spend is None or query["reviewSha256"] is None))):
        _hold("OUTCOME_STATE_SHAPE_REFUSED")
    value={k:query[k] for k in MATCH_FIELDS}
    wire=canonical(dict(value,schema=RECEIPT,audience=AUDIENCE,querySha256=_sha(query_wire),
        queryNonce=query["queryNonce"],originalRequestSha256=query["originalRequestSha256"],reviewSha256=query["reviewSha256"],
        state=state,lease=_item(lease),spend=_item(spend),issuedAt=now,expiresAt=query["expiresAt"]))
    packet(wire,bytes(64))
    return wire

def verify_outcome(enrolled,original,request,wire,signature,*,now,review_wire=None):
    if type(request) is not SignedOutcomeRequest:
        _hold("EXACT_SIGNED_OUTCOME_QUERY_REQUIRED")
    q=verify_outcome_query(enrolled,original,request.wire,request.signature,now=now)
    value=_exact(wire,RECEIPT_FIELDS);_verify(enrolled.history_key,signature,wire,RECEIPT)
    if value["schema"]!=RECEIPT or value["audience"]!=AUDIENCE or value["querySha256"]!=_sha(request.wire) or value["state"] not in (UNKNOWN,ISSUED,SPENT):
        _hold("OUTCOME_RECEIPT_BINDING_REFUSED")
    for k in MATCH_FIELDS|{"queryNonce","originalRequestSha256","reviewSha256"}:
        if type(value[k]) is not type(q[k]) or value[k]!=q[k]:
            _hold("OUTCOME_RECEIPT_ORIGINAL_CHANGED")
    if not _counter(value["issuedAt"]) or not _counter(value["expiresAt"]) or not q["issuedAt"]<=value["issuedAt"]<=now<value["expiresAt"]<=q["expiresAt"]:
        _hold("OUTCOME_RECEIPT_LEASE_REFUSED")
    state=value["state"];observed_lease=None
    if state==UNKNOWN:
        if value["lease"] is not None or value["spend"] is not None:_hold("OUTCOME_UNKNOWN_HAS_PROOF")
    else:
        lw,ls=unpack(canonical(value["lease"]))
        from PhoneCustodianChallengeWire import LEASE_FIELDS
        lease_record=_exact(lw,LEASE_FIELDS)
        # Historical receipt: validate at signed issue time, not now. The new
        # outcome query itself was independently verified unexpired/current.
        observed_lease=verify_lease(enrolled,original,lw,ls,now=lease_record["issuedAt"])
        if q["queryNonce"]==observed_lease.context.challenge:_hold("OUTCOME_QUERY_NONCE_REUSE")
        if state==ISSUED:
            if value["spend"] is not None:_hold("OUTCOME_ISSUED_HAS_SPEND")
        elif state==SPENT:
            if type(review_wire) is not bytes or q["reviewSha256"]!=_sha(review_wire):
                _hold("OUTCOME_EXACT_ORIGINAL_REVIEW_REQUIRED")
            review=_intent(review_wire,observed_lease.context.issued_at)
            original_fields=_historical_original(enrolled,original)
            for k in set(review)-{"schema","phase","challenge","issuedAt","expiresAt"}:
                if type(review[k]) is not type(original_fields[k]) or review[k]!=original_fields[k]:
                    _hold("OUTCOME_REVIEW_SOURCE_CHANGED")
            ctx=observed_lease.context
            if review["challenge"]!=ctx.challenge or review["issuedAt"]!=ctx.issued_at or review["expiresAt"]!=ctx.expires_at:
                _hold("OUTCOME_REVIEW_LEASE_CHANGED")
            sw,ss=unpack(canonical(value["spend"]))
            r=_exact(sw,SPEND_FIELDS);_verify(enrolled.custody_spend_key,ss,sw,ROLES["custody-spend"])
            expected={"schema":ROLE_RECORD,"audience":AUDIENCE,"role":ROLES["custody-spend"],"decision":"SPENT",
                "intentSha256":_sha(review_wire),"historyEpoch":ctx.history_epoch,"previousHeadSha256":ctx.previous_head,
                "previousSequence":ctx.previous_sequence,"sequence":ctx.previous_sequence+1}
            expected.update({k:review[k] for k in ("consumer","operationId","grantRef","grantGeneration","revocationGeneration","challenge")})
            if any(type(r[k]) is not type(v) or r[k]!=v for k,v in expected.items()) or not _ref(r["headSha256"],HEX64) or r["headSha256"]==ctx.previous_head:
                _hold("OUTCOME_SIGNED_SPEND_MISMATCH")
    return {"state":state,"productionAuthority":False,"canSend":False,"safeToRetry":False,
            "providerAcceptanceVerified":False,"providerDeliveryVerified":False,"independentOutcomeVerified":False}

class OutcomeExchange:
    """One read-only explicit query, not a send retry."""
    def __init__(self,identity_host,enrolled,original,request,*,now):
        if type(request) is not SignedOutcomeRequest:_hold("EXACT_SIGNED_OUTCOME_QUERY_REQUIRED")
        q=verify_outcome_query(enrolled,original,request.wire,request.signature,now=now)
        if type(identity_host) is not DesktopHostLifecycle:
            _hold("OUTCOME_ACTUAL_IDENTITY_REQUIRED")
        identity=identity_host.private_connections_identity()
        if identity is None or identity.principal_ref!=q["principal"] or identity.session_ref!=q["sessionRef"] or q["expiresAt"]>identity.expires_at:
            _hold("OUTCOME_CURRENT_IDENTITY_REQUIRED")
        self._host=identity_host;self._identity=identity
        self.enrolled=enrolled;self.original=original;self.request=request;self._used=False;self._lock=threading.Lock()
    def exchange_tls(self,raw,context,*,peer_fingerprint,server_hostname,review_wire=None,timeout=5,clock=lambda:int(time.time())):
        from PhoneCustodianTlsWire import PinnedTlsChannel
        with self._lock:
            if self._used:_hold("OUTCOME_QUERY_ALREADY_RETIRED")
            self._used=True
        verify_outcome_query(self.enrolled,self.original,self.request.wire,self.request.signature,now=clock())
        if not self._host.connections_identity_is_current(self._identity):_hold("OUTCOME_CURRENT_IDENTITY_CHANGED")
        with PinnedTlsChannel(raw,context,peer_fingerprint=peer_fingerprint,server_side=False,server_hostname=server_hostname,timeout=timeout) as channel:
            channel.send(self.request.wire,self.request.signature)
            w,s=channel.receive()
            result=verify_outcome(self.enrolled,self.original,self.request,w,s,now=clock(),review_wire=review_wire)
            if not self._host.connections_identity_is_current(self._identity):_hold("OUTCOME_CURRENT_IDENTITY_CHANGED")
            return result
