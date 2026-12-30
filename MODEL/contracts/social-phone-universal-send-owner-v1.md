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
