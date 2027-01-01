"""PHONE C5 exact purpose-specific original/review/spend/current-head seam.

Caller-supplied public keys and history cannot establish independent trust.
This module builds the real private review intent from existing Identity and
Phone owners, checks independently enrolled-role wire/signature consistency,
and ALWAYS retains HOLD. It neither issues consent nor contacts a provider,
mints a key, creates a ledger, accepts a caller-supplied root as production
authority, or connects a production custodian.
"""
from dataclasses import dataclass, field

from BlueFerryHostReplyPort import OriginalReply, original_commitment, valid_original
from PhoneDefaultRouteObservation import DEFAULT_ROUTE
from PhoneSendConnectionPreparation import (PhoneSendConnectionPreparation,
    PrivatePhoneSendPreparation, CONSUMER, NOTIFICATION_CONSUMER)
from PhoneNotificationBinding import PrivateNotificationBinding
from BlueFerrySocialProjection import PROFILE

from PhoneCustodianProtocol import (
    AUDIENCE, INTENT, ENROLLMENT, ROLE_RECORD, ROLE_NAMES, ROLES,
    HEX64, HEX32, REF, MAX, MAX_LEASE, PhoneC5Hold, canonical,
    _hold, _unique, _exact, _ref, _counter, _sha, _domain, _hash_fields,
    _verify, ENROLL_FIELDS, BASE_ROLE_FIELDS, SPEND_FIELDS, HISTORY_FIELDS,
)

@dataclass(frozen=True, slots=True, repr=False)
class ReviewContext:
    """Owner-provided independent-source fields, NOT verified evidence."""
    enrollment_ref: str
    grant_ref: str
    grant_generation: int
    revocation_generation: int
    history_epoch: str
    previous_head: str
    previous_sequence: int
    challenge: str = field(repr=False)
    host_id: str
    host_release_sha256: str
    provider_release_sha256: str
    peer_pid: int
    peer_uid: int
    peer_start_ticks: int
    seat_ref: str
    issued_at: int
    expires_at: int


@dataclass(frozen=True, slots=True, repr=False)
class PrivateExactReview:
    wire: bytes = field(repr=False)
    original: OriginalReply = field(repr=False)
    prepared: PrivatePhoneSendPreparation = field(repr=False)

    def display_for_authenticated_reviewer(self):
        """Keep raw exact original inside separately authenticated reviewer.

        This data is never a public QML/status export. Viewing this object does
        not prove a human saw it or approved. Actual C5 owner must enforce that.
        """
        return {"consumer": self.prepared.consumer, "route": DEFAULT_ROUTE,
                "recipient": self.original.recipient, "body": self.original.body,
                "operationId": self.original.operation_id}


def _route_digest(prepared):
    route = prepared.candidate_route
    return _hash_fields("postapollo.phone.default-route-commitment.v1",
                        {"profile":route.profile,"providerOwner":route.provider_owner,
                         "bluezOwner":route.bluez_owner,"devicePath":route.device_path,
                         "address":route.address,"scope":prepared.route_scope})

def _card_digest(binding):
    if type(binding) is not PrivateNotificationBinding:
        return None
    return _hash_fields("postapollo.phone.live-notification-card.v1",
                        {"id":binding.notification_id,"token":binding.token,"profile":binding.profile,
                         "handle":binding.incoming_handle,"providerOwner":binding.provider_owner,
                         "serverOwner":binding.server_owner})

INTENT_FIELDS = frozenset({
    "schema","audience","phase","operation","consumer","operationId","originalSha256",
    "principal","sessionRef","profile","routeScope","routeSha256","notificationCardSha256",
    "notificationChallenge","enrollmentRef","grantRef","grantGeneration","revocationGeneration",
    "historyEpoch","previousHeadSha256","previousSequence","challenge","hostId",
    "hostReleaseSha256","providerReleaseSha256","peerPid","peerUid","peerStartTicks","seatRef",
    "issuedAt","expiresAt",
})

def _intent_fields(wire, now, *, schema, phase, nonce_field):
    value = _exact(wire, (INTENT_FIELDS-{"challenge"})|{nonce_field})
    if (value["schema"] != schema or value["audience"] != AUDIENCE or value["phase"] != phase
            or value["operation"] != "messages.send" or value["consumer"] not in (CONSUMER, NOTIFICATION_CONSUMER)
            or value["routeScope"] != DEFAULT_ROUTE or not _ref(value["profile"], PROFILE)):
        _hold("PURPOSE_SCOPE_REFUSED")
    for key in ("operationId","principal","sessionRef","grantRef","hostId","seatRef"):
        if not _ref(value[key]): _hold("IDENTITY_FIELDS_REFUSED")
    for key in ("originalSha256","routeSha256","previousHeadSha256",nonce_field,
                "hostReleaseSha256","providerReleaseSha256"):
        if not _ref(value[key],HEX64): _hold("COMMITMENT_FIELDS_REFUSED")
    for key in ("historyEpoch","enrollmentRef"):
        if not _ref(value[key],HEX32): _hold("EPOCH_FIELDS_REFUSED")
    for key in ("grantGeneration","revocationGeneration","previousSequence","peerPid","peerUid",
                "peerStartTicks","issuedAt","expiresAt"):
        if not _counter(value[key]): _hold("COUNTER_FIELDS_REFUSED")
    if (not _counter(now) or not value["issuedAt"] <= now < value["expiresAt"]
            or value["expiresAt"]-value["issuedAt"] > MAX_LEASE):
        _hold("LEASE_REFUSED")
    if value["consumer"] == NOTIFICATION_CONSUMER:
        if (not _ref(value["notificationCardSha256"],HEX64)
                or not _ref(value["notificationChallenge"],HEX64)
                or value["notificationChallenge"] == value[nonce_field]):
            _hold("NOTIFICATION_BINDING_REQUIRED")
    elif value["notificationCardSha256"] is not None or value["notificationChallenge"] is not None:
        _hold("CROSS_SCOPE_NOTIFICATION_REFUSED")
    return value

def _intent(wire,now):
    return _intent_fields(wire,now,schema=INTENT,phase="ORIGINAL_REVIEW",nonce_field="challenge")

def _private_review_wire(connector, prepared, original, *, context, now, schema, phase, nonce_field, nonce, binding=None, rows=None):
    """Shared exact private recheck and wire commitments. No issuance or consent."""
    if (type(connector) is not PhoneSendConnectionPreparation or type(prepared) is not PrivatePhoneSendPreparation
            or not valid_original(original)
            or prepared.original_sha256 != original_commitment(original)):
        _hold("EXACT_ORIGINAL_REQUIRED")
    if prepared.consumer == CONSUMER:
        matched = binding is None and rows is None and connector.still_matches(prepared, original)
    elif prepared.consumer == NOTIFICATION_CONSUMER:
        matched = connector.still_matches_notification(prepared,original,binding=binding,rows=rows)
    else:
        matched = False
    if not matched or not _counter(context.expires_at) or context.expires_at > prepared.identity.expires_at:
        _hold("CURRENT_IDENTITY_ROUTE_OR_RECEIPT_REQUIRED")
    value = dict(schema=schema,audience=AUDIENCE,phase=phase,operation="messages.send",
        consumer=prepared.consumer,operationId=original.operation_id,originalSha256=prepared.original_sha256,
        principal=prepared.identity.principal_ref,sessionRef=prepared.identity.session_ref,
        profile=prepared.profile_id,routeScope=prepared.route_scope,routeSha256=_route_digest(prepared),
        notificationCardSha256=_card_digest(prepared.notification_binding),
        notificationChallenge=prepared.notification_binding.challenge if prepared.notification_binding else None,
        enrollmentRef=context.enrollment_ref,grantRef=context.grant_ref,grantGeneration=context.grant_generation,
        revocationGeneration=context.revocation_generation,historyEpoch=context.history_epoch,
        previousHeadSha256=context.previous_head,previousSequence=context.previous_sequence,
        hostId=context.host_id,hostReleaseSha256=context.host_release_sha256,
        providerReleaseSha256=context.provider_release_sha256,peerPid=context.peer_pid,peerUid=context.peer_uid,
        peerStartTicks=context.peer_start_ticks,seatRef=context.seat_ref,
        issuedAt=context.issued_at,expiresAt=context.expires_at)
    value[nonce_field]=nonce
    wire=canonical(value)
    _intent_fields(wire,now,schema=schema,phase=phase,nonce_field=nonce_field)
    return wire

def prepare_review(connector, prepared, original, *, context, now, binding=None, rows=None):
    """Actual existing private Identity/Phone recheck before constructing intent."""
    if type(context) is not ReviewContext:
        _hold("EXACT_ORIGINAL_REQUIRED")
    wire=_private_review_wire(connector,prepared,original,context=context,now=now,
        schema=INTENT,phase="ORIGINAL_REVIEW",nonce_field="challenge",nonce=context.challenge,binding=binding,rows=rows)
    return PrivateExactReview(wire,original,prepared)


def verify_reference_evidence(review, *, enrollment_wire, enrollment_signature, reference_root_public,
                              requester_wire, requester_signature, reviewer_wire, reviewer_signature,
                              spend_wire, spend_signature, history_wire, history_signature,
                              expected_enrollment_ref, readback_challenge, now):
    """Check actual detached signatures and exact original scope, no production authority.

    The root is deliberately labeled reference: supplying bytes here does not
    prove where it came from. A production adapter MUST authenticate the
    current independent custodian and enrolled pin out-of-band, reverify
    signed native origin and actual human reviewer, then atomically join
    original spend/effect ownership. There is no positive gate here.
    """
    if (type(review) is not PrivateExactReview or not valid_original(review.original)
            or type(review.prepared) is not PrivatePhoneSendPreparation):
        _hold("PRIVATE_REVIEW_REQUIRED")
    intent = _intent(review.wire, now)
    if (intent["originalSha256"] != original_commitment(review.original)
            or intent["operationId"] != review.original.operation_id
            or intent["consumer"] != review.prepared.consumer
            or intent["profile"] != review.prepared.profile_id
            or intent["routeSha256"] != _route_digest(review.prepared)
            or intent["notificationCardSha256"] != _card_digest(review.prepared.notification_binding)
            or intent["notificationChallenge"] != (review.prepared.notification_binding.challenge if review.prepared.notification_binding else None)
            or intent["principal"] != review.prepared.identity.principal_ref
            or intent["sessionRef"] != review.prepared.identity.session_ref
            or intent["expiresAt"] > review.prepared.identity.expires_at):
        _hold("PRIVATE_ORIGINAL_MISMATCH")
    enrolled = _exact(enrollment_wire,ENROLL_FIELDS)
    _verify(reference_root_public,enrollment_signature,enrollment_wire,ENROLLMENT)
    if (enrolled["schema"] != ENROLLMENT or enrolled["audience"] != AUDIENCE
            or enrolled["enrollmentRef"] != expected_enrollment_ref
            or not _counter(enrolled["minimumSequence"]) or enrolled["minimumSequence"] > intent["previousSequence"]
            or not _counter(enrolled["expiresAt"]) or enrolled["expiresAt"] < intent["expiresAt"]
            or type(enrolled["consumers"]) is not list or not enrolled["consumers"]
            or any(type(x) is not str or x not in (CONSUMER,NOTIFICATION_CONSUMER) for x in enrolled["consumers"])
            or len(set(enrolled["consumers"])) != len(enrolled["consumers"])
            or intent["consumer"] not in enrolled["consumers"]):
        _hold("ENROLLMENT_DOMAIN_OR_FLOOR_REFUSED")
    for key in ("enrollmentRef","principal","profile","routeSha256","hostId","hostReleaseSha256",
                "providerReleaseSha256","historyEpoch","revocationGeneration"):
        if type(enrolled[key]) is not type(intent[key]) or enrolled[key] != intent[key]:
            _hold("ENROLLMENT_OR_ROUTE_CHANGED")
    keys = enrolled["rolePublicKeys"]
    if type(keys) is not dict or set(keys) != set(ROLE_NAMES) or not all(_ref(x,HEX64) for x in keys.values()):
        _hold("EXACT_DISTINCT_ROLE_KEYS_REQUIRED")
    keys = {role:bytes.fromhex(raw) for role,raw in keys.items()}
    if len(set(keys.values()) | {reference_root_public}) != len(ROLE_NAMES)+1:
        _hold("ROLE_KEY_ALIAS_REFUSED")
    digest = _sha(review.wire)
    def check(role, decision, wire, signature, fields):
        record = _exact(wire,fields)
        _verify(keys[role],signature,wire,ROLES[role])
        if (record["schema"] != ROLE_RECORD or record["audience"] != AUDIENCE
                or record["role"] != ROLES[role] or record["decision"] != decision
                or record["intentSha256"] != digest):
            _hold("SIGNED_PURPOSE_OR_DECISION_REFUSED")
        for key in ("consumer","operationId","grantRef","grantGeneration","revocationGeneration","challenge"):
            if type(record[key]) is not type(intent[key]) or record[key] != intent[key]:
                _hold("SIGNED_ORIGINAL_OR_GENERATION_CHANGED")
        return record
    check("requester","ORIGINAL_REVIEW_REQUESTED",requester_wire,requester_signature,BASE_ROLE_FIELDS)
    check("reviewer","EXACT_ORIGINAL_APPROVED",reviewer_wire,reviewer_signature,BASE_ROLE_FIELDS)
    spend = check("custody-spend","SPENT",spend_wire,spend_signature,SPEND_FIELDS)
    for key in ("historyEpoch","previousHeadSha256","previousSequence"):
        if type(spend[key]) is not type(intent[key]) or spend[key] != intent[key]:
            _hold("CUSTODY_PREVIOUS_HEAD_REFUSED")
    if (not _ref(spend["headSha256"],HEX64) or spend["headSha256"] == intent["previousHeadSha256"]
            or not _counter(spend["sequence"]) or spend["sequence"] != intent["previousSequence"]+1):
        _hold("SPEND_HEAD_NOT_ADVANCED")
    history = check("current-history","CURRENT",history_wire,history_signature,HISTORY_FIELDS)
    if (not _ref(readback_challenge,HEX64) or readback_challenge == intent["challenge"]
            or readback_challenge == intent["notificationChallenge"]
            or history["queryChallenge"] != readback_challenge or history["originalState"] != "SPENT_ORIGINAL"):
        _hold("FRESH_CURRENT_QUERY_REQUIRED")
    for key in ("historyEpoch","headSha256","sequence"):
        if type(history[key]) is not type(spend[key]) or history[key] != spend[key]:
            _hold("CURRENT_HEAD_STALE_FORKED_OR_UNPROVEN")
    # Signature consistency with caller-fed reference material never closes
    # any of the independent C3e/C5 production gates.
    return {"state":"SIGNED_PHONE_SCOPE_REFERENCE_ONLY_HOLD","intentSha256":digest,
            "consumer":intent["consumer"],"productionAuthority":False,"canSend":False,
            "operatorEnrolledRootVerified":False,"independentCurrentHistoryVerified":False,
            "independentHumanConsentVerified":False,"durableOriginalSpendVerified":False}
