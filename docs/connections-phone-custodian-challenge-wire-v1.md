# PHONE // Original challenge lease and durable one-use custody seam

Builds on the [authenticated PHONE head/continuity wire](connections-phone-custodian-head-wire-v1.md) and existing [Phone protected owner](../MODEL/contracts/social-phone-universal-send-owner-v1.md). This is not a production issuer, authority service or permission toggle. It adds an exact requester-signed challenge request and separate custody-role signed receipt codec, plus actual disposable owner transaction proof. All reference outcomes retain HOLD.

## Actual mechanism

- The real Phone original preparation must still match its canonical signed
  Identity principal, session, current profile, route, consumer and exact
  original commitment. Requester signs only after full enrollment/ref/route/
  provider/host release/generation/floor checks; the same private source is
  rechecked after signer return. No recipient or message body enters this wire.
- The requester generates only the request nonce, not the issued challenge.
  Distinct request and lease signature domains are bound to the existing
  scoped requester and custody-spend role keys. The expected root, enrollment
  and exact scope remain protected owner configuration, never peer choices.
- The future custodian must authenticate the TLS peer mapping and actual
  C4b native process/release/active seat, use its own authoritative current
  enrollment and revocation/grant/epoch/head, and atomically check nonce and
  original uniqueness before issuing a fresh challenge. A receipt binds
  canonical exact request digest, operation/original commitment, consumer,
  enrollment, grant/revocation generations, prior head/sequence, request
  nonce and distinctly generated challenge, bounded by original/session
  lease and enrollment expiry. No lease implies send permission.
- Existing C5 original intent parsing and exact private source validation are
  shared with the challenge request so protected source semantics do not
  drift. A signed lease may be parsed into a review-context reference for the
  existing C5 reviewer; all positive production/challenge authority flags
  remain false. The existing C5 verifier still always returns HOLD.
- The independent future owner must verify actual protected human reviewer,
  exclusive original/challenge reservation, current revocation/epoch/head
  and exact two-role signatures at spend. A valid signed receipt or a
  test-created ReviewContext is not real approval. The production issue,
  spend, recovery and effect endpoints are intentionally still unmounted.
  Current history and protected issuer key custody cannot originate from this
  desktop's UI, caller-supplied objects, same-UID bus, fixture DB or key.

The one-attempt challenge client uses the existing pinned mutually authenticated
TLS channel. No endpoint selection or reconnect exists. A missing authenticated
receipt retires the attempt and requires a separate exact authenticated recovery
query; it never mints a new nonce/original to infer success.

## Actual disposable owner transaction proof

The owner fixture exists only inside the native tests. A temporary SQLite
transaction checks owner current head/sequence, pinned synthetic peer/seat,
grant/reference/generation and active state, verifies signed exact request
and independent fixture enrollment, rejects global duplicate request nonce
and original operation ID, generates a distinct challenge, signs a lease
and persists its exact bytes before any response. The same fixture consumes
only the exact known lease and actual existing C5 signed requester/reviewer
record, updates one-use state and exact synthetic history compare-and-swap
under a single transaction, then persists its signed spend before response.

Tests prove genuine spawned mutual TLS issue, exact persisted receipt and
actual TLS loss after commit without replay, real separate-process request race (exactly one wins), actual
process exit after durable lease or spend without returning an acknowledgment,
exact original/commitment recovery from reopened fixture storage, no new
original/retry, stale owner/revocation/expiry/peer refusal, and continuity
between actual signed Identity test session, the exact Phone original,
signed challenge lease, actual C5 review and signed fixture spend plus
separate fresh history-role reference readback. All are fictional; no actual
human C5 approval, protected seat measurement, independent rollback-resistant
administrator, phone data, credentials or Send. The fixture's synthetic
head algorithm and local database must not be promoted to production.
Recovery access shown here is fixture-private only; production requires an
authenticated exact original outcome query and retained independent history.

## Next implementation boundary

Select the administrative trust model and review real issuer deployment
before any positive production grant. With that decision, implement actual
owner-pinned certificate/enrollment/role mapping, independent durable history
and nonce storage, active-seat source and release verification (C4b), real C5
review presentation/approval, and authenticated original outcome query.
Connect the existing reply effect port only through verified scoped grant,
atomic spend/reservation and terminal recovery. User separately approves
installation/enrollment and first real send. No new local authority fallback.

## Authenticated exact-original outcome query

The distinct requester-signed read-only recovery wire now addresses the exact
immutable original request digest, original commitment, enrolled consumer,
grant/revocation generation and history epoch, optional exact original review
digest and a fresh bounded query nonce. It obtains the actual CURRENT native
Identity lifecycle principal/session and rechecks it after signing, before TLS
traffic and after signed reply. It does NOT read the phone/provider route during
recovery. The original issue/lease may be expired: their signatures are checked
historically at their issue times, while the new query itself needs fresh current
same-enrollment identity. This does not reissue or reactivate the old challenge.

A different signed Identity lifecycle with the same canonical principal can
request recovery while the independently configured owner admits the new session.
A changed/revoked/expired enrollment, changed release, or unauthorized seat still
fails closed. Recovery under a separately approved successor enrollment or
rotated root/history requires its own actual authority policy; it does not fall
back to a local database or reset an unresolved original. The current verified
enrollment floor must still admit the original reference.

A separate enrolled current-history role signs the exact response against the
query digest/nonce, scope and original. An issued record must carry the exact
custody-role signed historical lease. A spent record must also carry the exact
custody-role signed spend, the prior lease, and match the requester's retained
immutable C5 original-review digest, original fields and predecessor/sequence.
Unknown or missing proof is UNKNOWN_REFERENCE_HOLD, never permission to retry.
All results state canSend:false, safeToRetry:false, productionAuthority:false,
providerAcceptanceVerified:false and providerDeliveryVerified:false. Spending
a challenge is not proof that the provider accepted or delivered a message.

The one-attempt client uses existing pinned TLS with no reconnect or fallback.
The disposable fixture owner atomically checks independently held synthetic
current peer/session/enrollment/generation, exact original storage and nonce
uniqueness before history-role response. Genuine private spawned TLS recovery
of the exact consumed original, expired issue/lease recovery without provider
reads, new signed identity session, unknown, wrong role/query and logout/revoked
owner refusal are tested. This remains a reference exercise on one administrative
domain, not an actual protected service. See the
[activation plan](connections-phone-send-activation-path.md) for the operator's
trust-model choice and exact remaining production milestones.
