# Social PHONE // Direct reply owner boundary

The actual Social PHONE feed previously disabled sending unconditionally. The
existing remembered Personal consent is read-only and cannot authorize sending.
This change adds the existing feed's conditional reply ingress, pending/accepted/
refused/unknown presentation, and the host-only provider port. **No production
reply host is installed.** No permission or trust change. A real authorized Phone
owner remains necessary.

The verified BlueFerry 0.9.1 [Messages1 API](https://github.com/erikwb/blueferry/blob/v0.9.1/src/blueferry/dbus_service.py)
offers Send(recipient,body), returns a transfer string; [backend operations](https://github.com/erikwb/blueferry/blob/v0.9.1/src/blueferry/backend_operations.py)
use exact recipient delivery through MAP. The port admits only an existing direct
thread, with reply-ready true and exact single provider recipient equal to the
owner-approved original. Never infer a destination from display name, contact
card, or group. No group sends, new conversations, delivery-status claim, or
automatic reroutes. Provider acceptance is not verified handset delivery.

Minimum required production handoff: existing Identity/Connections/Phone owner
must authenticate caller, bind exact Personal principal/profile/line, publish an
independent revocable messages.send grant and direct-thread eligibility, allocate
an original ID from the explicit SEND, reserve its exact recipient/body durably
before provider method call, serialize with revocation, and provide matching
outcome query after restart. All uncertain outcomes retain the reservation; no
silent retry or new original while unresolved. The read pilot and QML are not
that authority; same-user D-Bus alone is insufficient. The QML host is null by
default. Its generic fixture callbacks cannot authenticate a caller.

The real host port is import-only, reuses existing unique-owner source and
profile observation; it does not activate a service. All exceptions after
reservation are conservatively UNKNOWN. The terminal UI success serial is
scoped to original context and conversation. No optimistic message is appended.
Refresh continues through the existing separate read owner. A lost UI receipt
or host change inhibits additional sending in that view; restart durability
belongs to the future original-operation owner, not the UI.

Tests use fictional recipients, an inert provider, and native Qt QML intent
fixture. No phone, network, real recipient, credentials or host data was touched.
