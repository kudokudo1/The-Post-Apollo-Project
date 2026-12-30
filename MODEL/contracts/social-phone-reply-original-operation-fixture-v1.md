# PHONE // Exact original-operation host integration (disposable)

This is the next scope after the direct reply owner boundary. It does not create
a production service, credentials, grant or real sender. C2a's CLOSED gate and
the remembered Personal read grant are unchanged.

The actual QML reply view now observes an owner-provided authorization revision
so grant/revoke is visible without remounting. The host must independently
re-evaluate every operation, never authorize based on UI visibility.

## Tested sequence
- Reuse Phone P1 TrustedPhoneGrantFixture with exact fictional authenticated
  principal/session, Personal profile/line, independent messages.send, explicit
  reviewer confirmation, and a durable immutable grant generation. Read-only
  consent cannot send. Revoke interrupts prepared originals, changes generation.
- Use a private AF_UNIX SOCK_SEQPACKET socketpair, actual per-packet
  SCM_CREDENTIALS and kernel process start ticks (Connections C5b primitives).
  No listener, socket path, executable command, real route, or grant mutation
  exposed to the packet sender. Duplicate JSON keys and nonfinite input refused.
- The owner resolves the exact approved direct conversation and recipient from
  its fixed fixture; UI passes only context/conversation/body. Prepare records
  one original ID, generation and exact original fingerprint, without storing
  plaintext text or number in the receipt DB. Before invoking the actual
  BlueFerry port's send provider, the original is durably reserved.
- Provider acceptance reports terminal provider acceptance (not delivery).
  Duplicate dispatch queries existing result. A timed-out actual fixture
  dispatch, process death after reservation, or failed terminal recording yields
  UNKNOWN. New originals are blocked across restart and new grant until trusted
  recovery exists. A merely prepared original is refused after restart.
- Independent exact query returns original ID/generation/status only. No payload
  disclosure. Same fixed personal fixture scope; not a multi-user trust model.
- Native Qt test exercises the real BlueFerryReplyView, explicit grant/revoke,
  existing QML owner reply signal, actual credentialed packet and inert provider.

## What must happen to enable real personal phone replies

The existing Universal Connections C2a broker is intentionally CLOSED;
DesktopSessionHost, C5b/C5c/C5d and P1 PHONE grants remain fixture/proposed-only.
C5d authenticates a test executable role, not a human reviewer. The Social
PHONE identity/host handoff is awaiting acceptance by the actual Identity /
Connections / Phone owners. They must bind the authenticated principal,
profile and verified line, issue separate revocable messages.send consent,
use their existing protected IPC and durable original-operation store, and
authorize one live test separately. No new trust root or authority is added
here. In particular the fixture journal cannot be used on real data or as a
production authorization store. Do not install or activate it.

The final Phone owner must securely persist the original commitment and
reservation with authenticated recovery query; the real recovery mechanism
may need the exact original encrypted request rather than only its hash.
The fixture leaves unknown held intentionally and does not invent a resolution.
