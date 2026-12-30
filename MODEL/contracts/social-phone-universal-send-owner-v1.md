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
- The actual ConnectionsBrokerPolicy registers only blueferry-phone /
  social-phone / messages.send. All grants remain closed. It is shown in the
  existing permanent Social PHONE DEVICE permission section; no inert switch,
  new app, login, device grant or send capability is advertised.
- Connections' host-private PhoneSendConnectionPreparation accepts the actual
  Identity lifecycle object (not a UI identity or caller-supplied principal)
  and matches the current signed identity lifetime to the exact existing
  BlueFerry original, including operation ID, candidate profile/line and
  recipient/body commitment. Changed original or revoked identity fails the
  recheck. This prepares the existing owner's protected consent request
  boundary, without creating a competing authorizer. The connector has no
  method that dispatches or obtains a grant.

## Remaining exact provider enrollment and C5 consent

BlueFerry v0.9.1 only proves a running daemon's profile and active MAP. Its
[Messages1.Send](https://github.com/erikwb/blueferry/blob/v0.9.1/src/blueferry/dbus_service.py)
accepts recipient + body, not an explicit SIM/line selection, and returns an
OBEX transfer reference, not carrier delivery or the selected originating
line. BlueZ pairing and a phone number entered by the operator are not proof.
For the secure design, require an owner-enrolled line receipt bound to the
exact authenticated principal, handset/profile and provider transport route,
with live provider evidence that this particular outgoing route is still
the verified one. If BlueFerry/MAP cannot attest the route, obtain a real
provider-side or handset-side binding (or deliberately revise the scope in a
separate reviewed architecture decision); do not pretend a SIM is verified.

C3e independent enrolled host provenance/one-use challenge and C5 genuine
separate per-operation consent remain owner prerequisites, as recorded in
[PHONE dependency issue #1885](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/1885).
The user-facing permission request belongs in the existing DEVICE section,
but the actual issuer must bind the exact original commitment, identity
session, provider/profile/line, grant and revocation generation to durable
reservation and authenticated outcome query before calling the existing
BlueFerryHostReplyPort. The earlier #5906 original-operation fixture proves
behavior, not a production grant store. Do not activate it as authority.
The current Personal read flow remains independent and unchanged.

Exact notification activation uses the same forthcoming verified connection
identity, with a distinct read grant and provider-issued activation receipt
binding profile/line/native message handle and generation. Existing BlueFerry
only targets its own GTK/Qt/Quickshell clients; no PA activation is claimed.

## Verification

Actual existing RS256 token verifier exercised with disposable signed claims,
real owner callback and the exact PHONE original preparation. No sockets or
real identity required for this fixture. Existing HTTPS + loopback integration
test extends to the same connection binding and remains in hosted CI. Existing
read/send fixture and native DEVICE policy contract stay separate. No real
account, credentials, provider call, send, device binding or grants.
