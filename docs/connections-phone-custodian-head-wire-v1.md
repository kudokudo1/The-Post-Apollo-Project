# PHONE // Authenticated independent current-head wire groundwork

First read-only host-private wire operation for the future independent Connections custodian, following [the existing local-to-independent migration](connections-c3e-local-development-to-independent-custodian-migration.md) and [the PHONE owner contract](../MODEL/contracts/social-phone-universal-send-owner-v1.md). Not a new authority, grant store, daemon, installer or provider send operation. Social and Notifications retain separate scopes; production HOLD.

## Exact mechanism

The future custodian and installed gateway must already hold their independently enrolled public root fingerprint and expected Phone enrollment identity. The code accepts that configuration explicitly; a peer packet cannot choose the root, profile, route, release, scope, epoch or revocation generation. A root-signed existing C5 enrollment record binds four distinct role keys and minimum history sequence. This change extracts the unchanged existing C5 canonical encoding, signature domain and enrollment schema into a shared module. Existing exact-original C5 review remains unchanged and deny-only.

1. The requesting host signs a fresh nonce, exact consumer, history epoch, expected prior head and sequence, minimum sequence, revocation generation, enrollment identity and bounded issue/expiry with the enrolled requester key. The private sign callback receives domain-separated canonical bytes, not operation authorization. No recipient, body, contact, credential or phone number is in this read-only query.
2. The custodian-side parser admits only exact canonical authenticated queries using its independently configured enrollment. It cannot issue a challenge or mutate storage. The future real owner obtains its current head and signs the canonical receipt with its distinct enrolled current-history key.
3. The client verifies the signature, original query digest, random nonce, exact scope, enrollment, epoch, revocation generation, bound time window and previously observed history floor. Lower sequence, equal-sequence fork, same-head advance, wrong key or cross-scope are rejected. Even an authentic advanced sequence is HOLD until independent history continuity is proven.
4. A query object retires on its first response/transport attempt, successful or otherwise. No automatic retry or fallback exists. The anonymous bounded local SOCK_SEQPACKET adapter exercises exact canonical messages; closes any unexpected received descriptors before all EOF/truncation/shape refusal paths, including zero-length packets. It is not the cross-machine transport.
5. All result paths remain productionAuthority:false, canSend:false. A configured fingerprint alone cannot prove actual independently administered custody, signed installed release, active human approval, or fresh authoritative history; those are still explicit owner gates. A signed response does not mean permission or a settled original message.

## Actual test

A spawned independent interpreter generates the current-history test key; the requester test holds its own key and signs an enrollment under disposable fixture root. The separate subprocess receives only its public enrollment pins and exact request, verifies it, and sends a signed response via a genuine Unix packet. No real phone, provider, credential, host socket, remote account or live authority is used. Tests also exercise wrong signer, death/EOF, one-attempt retirement, stale and forked responses, role alias, scope/generation/expiry/admission mismatches, malformed framing and genuine imported FD cleanup. Existing C5 preparation workflow reruns its original tests and the new native split-process test.

## Next authorized development (no activation)

- Specify and independently review the C3e custodian actual authenticated cross-host transport and authority-owned history continuity, fresh issuance, revocation, signed durable spend and original-operation outcome lookup. A test-only SQLite database cannot become the authority by configuration.
- Operator chooses independent administrator/machine, verifies the initial root and distinct role pins out of band, agrees independent key/history/backup/recovery custody and signed release. A writable NAS share cannot qualify; a separately administered second PC is a candidate.
- C4b verifies exact installed gateway, native process/seat and approved provider/handset binding; C5 presents authenticated exact human approval and binds the spend/reservation to the actual original. Connect the existing BlueFerry reply port only after these separately verified admissions.
- Actual package installation, phone enrollment and first live send remain separate operator approvals. No UI toggle is added while closed.

## Mutually authenticated stream transport

The same signed query now has a deploy-neutral mutually authenticated TLS 1.3
adapter, with no chosen endpoint/listener or certificate installer. The
future independently enrolled host provides an already connected stream,
a protected CA context with certificate validation on both sides, the expected
server hostname and exact leaf certificate SHA-256 pin. Peer certificate pins
cannot come from the message or replace the authority root/role enrollment.
The TLS channel requires both mutual certificate validation and exact peer
pin, and the query/receipt still require their distinct Ed25519 role signatures.
A protected deployment must own this mapping, not accept a caller-prepared
VerifiedEnrollment or TLS context as proof of authority.

The channel uses a single monotonic deadline across the handshake and both
framed stream messages, bounded by five seconds. One 4-byte big-endian
length prefixes exact canonical signed packets. One request and one response
are allowed in the proper direction; no reconnect, fallback, automatic retry
or extra message operation exists. Partial/truncated frames, timeout, missing
or mismatched peer certificates, wrong hostname and unverified contexts remain
HOLD/UNKNOWN. Socket ownership is exclusive after valid construction.

Actual spawned TLS tests use temporary synthetic CA and client/server
certificates on anonymous connected UNIX stream pairs; the same SSL stream
adapter accepts preconnected TCP sockets for a future cross-machine deployment.
They exercise real OpenSSL mutual handshake and authentic signed role response,
missing client certificate, wrong pins/hostname, truncated authenticated frame,
and the monotonic deadline. This is not a real deployed TCP remote service,
physical independence, TLS pin provisioning or a trusted history assertion.

Current-head is a read-only observation; a fresh signed read query alone does
not imply global history freshness. Before implementing a mutating challenge
issuer, jointly authenticate the actual protected peer and active seat,
recheck owner-current revocation and exact enrollment, enforce nonce
retirement under durable custody, and atomically validate, snapshot and sign
with the owner-held history. Original issue/spend/recovery needs this stronger
boundary and cannot be connected to this read-only result.

## Bounded signed transition continuity

A distinct requester-signed query schema and signature domain requests
continuity explicitly. The requester cannot silently downgrade to a plain
head response; even a contradictory local policy refuses before sending.
The separate history-role signed proof binds the exact original query,
scope/enrollment/epoch/generation, separately signed observed head and a bounded
ordered list of the existing C5 custody-spend role signed records. Both TLS and
private packet exchange use the same parser. Existing plain head queries retain
their exact behavior and remain HOLD.

Every edge is signed by the enrolled distinct custody-spend role; exact C5
record schema, purpose, scope, revocation generation, prior head and monotonic
sequence are verified. Gaps, forks, repeated original IDs, repeated challenges,
head cycles, wrong role, cross-scope, missing/extra edges and terminal mismatch
refuse. Maximum two transitions in one exact packet; a larger span requires
a future specific paged authenticated history operation, never partial success.
Zero edges are valid only from an identical already-known head. No other
consumer's records or message text are admitted.

The existing C5 spend record does not itself include enrollmentRef (the
separate history-role proof binds it). The independently administered
custodian must ensure unique role keys and history epochs per enrollment/
purpose and own current revocation, history continuity and original custody;
this reference verifier cannot establish that from caller-created pins.
A contiguous signed chain is cryptographic reference continuity, not a
verified live global history, human review, original spend permission or
authorization to dispatch. All production flags remain false. Scope-specific
cross-consumer history cannot be inferred, leaked or skipped.

Actual tests cover bounded zero/one/two-edge proofs, stale/forked/missing/
duplicate/cross-role/generation and cross-scope refusal, explicit policy
downgrade before traffic, and a spawned mutual TLS signed two-edge response.
An ordinary signed response to the signed continuity request refuses.
