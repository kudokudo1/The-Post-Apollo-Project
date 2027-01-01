"""Bounded PHONE custody-spend chain verification, always HOLD.

Uses the actual existing C5 signed spend schema and role key. A verified
chain proves exact reference continuity to a signed observed head, not
globally current independent custody or review/spend authority. The real
custodian must own distinct purpose histories and never expose other scopes.
"""
from PhoneCustodianProtocol import (AUDIENCE, ROLE_RECORD, ROLES, SPEND_FIELDS,
    HEX64, REF, canonical, _exact, _verify, _counter, _ref, _sha, _hold)
from PhoneCustodianHeadWire import CurrentHeadQuery, QUERY_FIELDS, QUERY_CONTINUITY, packet, unpack, _query

PROOF=AUDIENCE+"/current-head-continuity.v1"
PROOF_FIELDS=frozenset({"schema","audience","consumer","enrollmentRef",
    "historyEpoch","revocationGeneration","querySha256","headReceipt","transitions"})
MAX_TRANSITIONS=2

def _signed_item(wire,signature):
    # Reuse existing strict packet grammar, nested as canonical JSON object.
    return _exact(packet(wire,signature),frozenset({"wire","signature"}))

def continuity_wire(query,query_wire,head_wire,head_signature,transitions):
    """Pure response encoding; no issuer, review, private key or ledger.
    A future enrolled owner must choose transitions from its authoritative
    scope and verify the current query/epoch while atomically reading history.
    """
    if type(query) is not dict or query!=_exact(query_wire,QUERY_FIELDS) or query["schema"]!=QUERY_CONTINUITY or type(transitions) not in (list,tuple) or len(transitions)>MAX_TRANSITIONS:
        _hold("CONTINUITY_PROOF_LIMIT")
    wire=canonical(dict(schema=PROOF,audience=AUDIENCE,consumer=query["consumer"],
        enrollmentRef=query["enrollmentRef"],historyEpoch=query["historyEpoch"],
        revocationGeneration=query["revocationGeneration"],querySha256=_sha(query_wire),
        headReceipt=_signed_item(head_wire,head_signature),
        transitions=[_signed_item(wire,sig) for wire,sig in transitions]))
    # Include outer transport overhead in admission before the history signer.
    packet(wire,bytes(64))
    return wire

def verify_continuity(query,wire,signature,*,now):
    if type(query) is not CurrentHeadQuery:
        _hold("EXACT_CURRENT_HEAD_QUERY_REQUIRED")
    enrolled=query.enrolled;q=_query(enrolled,query.wire,query.signature,now)
    if q["schema"]!=QUERY_CONTINUITY:_hold("SIGNED_CONTINUITY_QUERY_REQUIRED")
    packet(wire,signature)
    value=_exact(wire,PROOF_FIELDS);_verify(enrolled.history_key,signature,wire,PROOF)
    if value["schema"]!=PROOF or value["audience"]!=AUDIENCE or value["querySha256"]!=_sha(query.wire):
        _hold("CONTINUITY_QUERY_BINDING_REFUSED")
    for k in ("consumer","enrollmentRef","historyEpoch","revocationGeneration"):
        if type(value[k]) is not type(q[k]) or value[k]!=q[k]:
            _hold("CONTINUITY_ENROLLMENT_SCOPE_REFUSED")
    head_wire,head_sig=unpack(canonical(value["headReceipt"]))
    observed=query._verify(head_wire,head_sig,now)
    transitions=value["transitions"]
    if type(transitions) is not list or len(transitions)>MAX_TRANSITIONS or len(transitions)!=observed["sequence"]-q["knownSequence"]:
        _hold("CONTINUITY_EXACT_BOUNDED_SPAN_REQUIRED")
    previous=q["knownHeadSha256"];seq=q["knownSequence"];heads={previous}
    nonces=set();operations=set()
    for item in transitions:
        edge,edge_sig=unpack(canonical(item))
        r=_exact(edge,SPEND_FIELDS)
        _verify(enrolled.custody_spend_key,edge_sig,edge,ROLES["custody-spend"])
        if (r["schema"]!=ROLE_RECORD or r["audience"]!=AUDIENCE or r["role"]!=ROLES["custody-spend"] or r["decision"]!="SPENT" or
                r["consumer"]!=q["consumer"] or r["historyEpoch"]!=q["historyEpoch"] or type(r["revocationGeneration"]) is not int or
                r["revocationGeneration"]!=q["revocationGeneration"]):
            _hold("CONTINUITY_EDGE_SCOPE_OR_ROLE_REFUSED")
        if (not _ref(r["intentSha256"],HEX64) or not _ref(r["challenge"],HEX64) or not _ref(r["operationId"],REF) or not _ref(r["grantRef"],REF) or
                not _counter(r["grantGeneration"]) or not _counter(r["previousSequence"]) or not _counter(r["sequence"]) or
                r["previousSequence"]!=seq or r["sequence"]!=seq+1 or r["previousHeadSha256"]!=previous or
                not _ref(r["headSha256"],HEX64) or r["headSha256"] in heads or r["challenge"] in nonces or r["operationId"] in operations):
            _hold("CONTINUITY_EDGE_GAP_FORK_OR_DUPLICATE")
        previous=r["headSha256"];seq=r["sequence"];heads.add(previous);nonces.add(r["challenge"]);operations.add(r["operationId"])
    if seq!=observed["sequence"] or previous!=observed["headSha256"]:
        _hold("CONTINUITY_TERMINAL_HEAD_MISMATCH")
    return dict(observed,state="SIGNED_CONTIGUOUS_REFERENCE_HISTORY_HOLD",
        verifiedReferenceSpan=len(transitions),independentCurrentHistoryVerified=False,
        independentCustodianVerified=False,productionAuthority=False,canSend=False)
