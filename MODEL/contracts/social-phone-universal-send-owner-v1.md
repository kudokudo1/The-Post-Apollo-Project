# Social PHONE // Universal Sign-In + Connections protected send boundary

Operator has chosen the stronger route: use the existing Universal Sign-In
identity and Universal Connections authorization owner, not a new login, a
local UID preference, or Bluetooth pairing as send authority.

## Implemented owner connection

- The actual Identity DesktopSessionHost now resolves the existing
  DurableContextStore issuer+provider-subject map through its private host-owned
  resolver, retaining the actual canonical principal and fresh session reference
  only after its existing verified OIDC callback. No mapping means ordinary
  sign-in still works but Connections remains held. Mapping loss/replacement
  invalidates that binding. Both clear on expiry/logout; the owning
  DesktopHostLifecycle requires an explicit active-seat callback and rechecks
  on each access. No token, subject, principal or session reference reaches the
  existing read-only public display or its IPC. This host reference is not a
  signed attestation or protected provider grant.
- The actual ConnectionsBrokerPolicy registers BlueFerry messages.send for distinct Social PHONE and Notifications PHONE consumers, both CLOSED. All grants remain closed. It is shown in the
  existing permanent Social PHONE DEVICE permission section; no inert switch,
  new app, login, device grant or send capability is advertised.
- Connections' host-private PhoneSendConnectionPreparation accepts the actual
  Identity lifecycle object (not a UI identity or caller-supplied principal)
  and matches the current signed identity lifetime to the exact existing
  BlueFerry original, including operation ID, candidate profile/default route and
  recipient/body commitment. Changed original or revoked identity fails the
  recheck. This prepares the existing owner's protected consent request
  boundary, without creating a competing authorizer. The connector has no
  method that dispatches or obtains a grant.

## Remaining exact provider enrollment and C5 consent

Operator explicitly chose the securely enrolled exact Personal iPhone's
default messaging route. The handset chooses the SIM, Apple Messages account
and transport; neither PA nor BlueFerry verifies the selected originating
line or account. This is not a corporate or organization grant. BlueFerry
v0.9.1 [Messages1.Send](https://github.com/erikwb/blueferry/blob/v0.9.1/src/blueferry/dbus_service.py)
accepts recipient + body and returns an OBEX transfer reference, not delivery.

The private candidate observes the actual unique running BlueFerry owner,
exact configured profile and address, active MAP, and one matching currently
bonded, paired, connected BlueZ Device1 under a pinned BlueZ owner. It rechecks
both sources, refuses multiple matches and changed routes, and never exposes
addresses/paths/owners publicly. The fixed typed scope is
iphone-default-messaging-v1 (the legacy original line field carries this
scope, not a phone line). This is a consistency observation only: local
configuration and D-Bus ownership are not protected provider attestation.
An independently authenticated owner must securely enroll this handset and
actual provider and bind the exact route to the canonical principal and
revocation generation. No enrollment/consent is created by observation.

C3e independent enrolled host provenance/one-use challenge and C5 genuine
separate per-operation consent remain owner prerequisites, as recorded in
[PHONE dependency issue #1885](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/1885).
The user-facing permission request belongs in the existing DEVICE section,
but the actual issuer must bind the exact original commitment, identity
session, provider/profile/default route, grant and revocation generation to durable
reservation and authenticated outcome query before calling the existing
BlueFerryHostReplyPort. The earlier #5906 original-operation fixture proves
behavior, not a production grant store. Do not activate it as authority.
The current Personal read flow remains independent and unchanged.

Exact notification activation uses the same forthcoming verified connection
identity, with a distinct read grant and provider-issued activation receipt
binding profile/handset/default route/native message handle and generation. Existing BlueFerry
only targets its own GTK/Qt/Quickshell clients; no PA activation is claimed.

## Verification

Actual existing RS256 token verifier exercised with disposable signed claims,
real owner callback and the exact PHONE original preparation. No sockets or
real identity required for this fixture. Existing HTTPS + loopback integration
test extends to the same connection binding and remains in hosted CI. Existing
read/send fixture and native DEVICE policy contract stay separate. No real
account, credentials, provider call, send, device binding or grants.


## Notification-card reply preparation and remaining production work

The installed BlueFerry 0.9.1 provider's actual libnotify message sink advertises
only `default / Open conversation` for a message handle. It stores the
notification ID-to-message handle association privately. No inline reply or
authenticated handle receipt is exposed by that notification. Its native
default action opens a provider client; PA must not parse the optional command
hint, match a contact/title, or reinterpret the native action as permission
to send. The existing card's live Open conversation action therefore remains
a native-client handoff only. Expired/history cards cannot recreate the action.

The new CLOSED `notifications-phone / messages.send` catalog entry is separate
from Social PHONE. The existing Device panel explains the present route and
actual blockers. No switch, token or grant was added. The host-private
`resolve_notification_original` now resolves an exact incoming handle against
the already authorized normalized provider thread rows, rejects duplicate,
outgoing, group, non-ready and ambiguous recipient sets, and returns a
private original candidate. It cannot accept a notification title, make
provider I/O, grant authority, reserve or dispatch. A future protected owner
must authenticate the notification receipt, verify current profile/paired
route, hold the original, and recheck the exact commitment with that receipt
before invoking the existing reserved reply port.

**Concrete route to production (not installation instructions):**
1. Code: the independent Connections custodian needs an authenticated endpoint,
   independently enrolled root/release and receipt roles, current history,
   one-use challenge spend/revoke, and recovery lookup. Existing local test
   ledgers remain diagnostic-only.
2. Operator: designate a separately administered spare machine or isolated NAS
   compute environment with keys/history/backups not restorable by the PA
   desktop; approve the out-of-band public root fingerprint, recovery plan,
   installation and later cutover. A desktop-writable NAS share is not a
   custodian. See `docs/connections-c3e-local-development-to-independent-custodian-migration.md`.
3. Code: qualify the signed installed Silverblue gateway/process/seat witness
   with that custodian and actual protected active-seat exact-operation review.
   CI signed-denial and generic Polkit success do not qualify on their own.
4. Code: BlueFerry's notification origin needs a reviewed provider-side change:
   a fresh challenge-bound live notification-to-native-handle resolution for
   the admitted notification server/daemon generation and paired profile.
   It must retire on replacement, close or route change. Provider 0.9.1
   authorizes D-Bus callers by same Unix UID and rate limits, not authenticated
   application identity. No installed provider modification was made here.
5. Connect the authenticated notification receipt and protected consent into
   the existing exact original resolver, durable reservation and send port,
   retaining UNKNOWN on lost acknowledgment. Verify isolated native failure
   cases and obtain separate approval for first real test.

No extra phone account, fake signer, test authority or production enrollment
is introduced. Native QML exact scope/Device tests, host-port resolver and
original-operation fixture pass with fictional data. Installed provider source
was inspected read-only; no real contact, message, phone identifier or send.

## Provider binding implementation increment

The review-only pinned BlueFerry adaptation and exact host-private parser
now cover the live notification correlation step described above. See
`integrations/blueferry/README.md`. Notification preparation explicitly carries
`notifications-phone` instead of Social's `social-phone` scope, rejects
reusing the original challenge, and re-resolves the incoming handle and exact
recipient on a fresh receipt. Neither this preparation nor the provider
binding grants permission. They are not installed or reachable from live UI.

**Actual remaining production owner requirements:**

- Operator appoints independent C3e custodian hardware and administrator
  per the approved local-first/independent-later migration; approves pinned
  public root fingerprint, roles, new protected history epoch, independent
  backup/recovery, signed release and cutover. No local test ledger or
  current desktop keyring may replace this ceremony.
- Owners qualify installed C4b Silverblue gateway, exact running release,
  protected process/seat, custodian-issued one-use challenge, and current
  independently held history. Keep actual authenticated Identity canonical
  principal/session bound and invalidated on logout/expiry.
- Enroll exact Personal iPhone/default-route and signed BlueFerry provider
  identity under that owner. Pairing and opaque UUID readback alone are not
  this enrollment.
- Notification server native same-connection readback relay must be reviewed
  and bound to this protected owner; do not transfer raw hints/handles to
  history or expose a generic same-UID helper. UI scope remains unavailable
  until actual relay and independent origin are connected.
- Independent C5 reviewer presents exact candidate recipient/body and
  distinct Social or Notifications `messages.send` purpose; authenticated
  approved grant/spend must bind original commitment, principal/session,
  profile/route, provider/current generation, consumer, expiry/revocation.
  Reserve exact original durably before provider effect, serialize with
  revocation, return matching receipt and independently authenticated
  recovery lookup. If dispatch outcome is uncertain, retain original fence,
  never retry under a new ID or grant.
- Review the provider's patched package and Quickshell native relay package
  against pinned signed releases; separate operator installation, actual
  enrollment and first real test-send approvals. A green CI, source build,
  pair or previous read preference is not permission to send.

## PHONE-specific exact C5 review/spend handoff (owner source)

`PhoneC5ReviewEvidence.prepare_review` uses the actual current private
Identity/Phone preparation and rechecks exact Social or Notifications scope.
Notifications must have a fresh live binding and exact incoming native handle
resolved to the same single direct recipient. A real protected reviewer can
receive the exact untouched recipient/body **inside the protected owner**;
signed/audit intent uses the original commitment, no plaintext message or
recipient. The intent additionally binds canonical principal/session,
Personal profile, default route commitment, provider/host release, peer
PID/UID/birth/seat, specific consumer, enrollment/grant generations, history
epoch/head/sequence, and one-use challenge with a bounded expiry.

The proposed Phone-specific signed role handoff uses four separate,
purpose-bound keys under a separately pinned enrollment root: requester,
reviewer, custody-spend and current-history. All binding fields, expiry,
enrollment/revocation generation, original operation and challenge are exact.
The spend must advance the prior history head by one, and a distinct fresh
current-history query must establish that same committed head/sequence and
original spend. Stale, forked, changed recipient/body, changed source,
cross-consumer or aliased keys are refused. Current implementation accepts
only **reference material for consistency checking**; every positive
production authorization bit remains false even after valid signed fixture
evidence. The root and keys supplied by a test cannot be promoted to
independent trust, and a signed reviewer fixture is not human consent.

The actual BlueFerry host reply port additionally checks direct reply-ready
recipient, exact provider owner/current active profile and guard after durable
reservation, immediately before calling the fixed provider method. If those
change, it retains the original HOLD/UNKNOWN, does not call Send and never
retries under another original. Ambiguous duplicate/nonfinite provider JSON
is rejected at the shared native read parser. Existing isolated original
journal tests still exercise provider-effect acceptance, process-death after
reservation, duplicate denial, revocation and UNKNOWN across restart.

**Exact owner join to enable real use, not an alternative trust authority:**

1. Universal Connections C3e owner implements/authenticates current independent
   history and purpose-bound challenge issuance/spend/recovery using the
   separately enrolled root. The current repository's C3e signed role,
   current-history, native host-origin and C5 reviewer implementations are
   explicitly diagnostic/CI-only denial, not an existing positive production
   API. Do **not** promote them, borrow another purpose's signer, use an
   application-supplied root, or substitute a local SQLite file.
2. C4b installed native gateway owner verifies actual signed release, kernel
   socket peer/process birth/active logind seat, enrolled BlueFerry provider
   and exact Personal iPhone route. For Notifications, the reviewed pinned
   Quickshell dependency patch and private seqpacket relay transport need
   qualified compatible packages and this protected host endpoint.
3. Actual C5 owner obtains authenticated exact-human review (this original,
   this recipient, this body, this separate consumer) and atomically spends
   the independent grant/challenge. Verify independently current custody
   and serialize revocation with the original provider effect. A reviewer
   program's signature alone is not proof of a real human review.
4. Protected Phone effect owner binds these actual independent proofs to the
   existing host reply port's guard/reserve/finish and authenticated original
   recovery query, without exposing a signing key or direct provider send to
   QML. Missing, expired, revoked, uncertain, stale or forked evidence is HOLD;
   no automatic retry or fallback to same-UID access.
5. Operator appoints hardware/custodian and approved administrator, verifies
   the independent public root and release/receipt/reviewer roles out-of-band,
   obtains independent antirollback/current-state/recovery qualification,
   and separately authorizes actual installation/enrollment and first live
   send. A dedicated spare computer or separately administered isolated NAS
   compute can qualify; a writable NAS share, ordinary VM/container on the
   same administrative/rollback domain, or TPM alone does not. A same-machine
   isolated hardware-backed authority could only be considered after proving
   independently controlled administration, nonrollback monotonic history,
   key custody and backup/recovery; it is not currently approved or verified.
