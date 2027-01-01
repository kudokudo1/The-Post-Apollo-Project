# BlueFerry native notification profile presentation

Upstream BlueFerry v0.9.1 (`77ff1f657aeea08cdb86e32cced865ca88d405ab`) emits
MAP messages as `BlueFerry`, `phone-symbolic`, and (when a message handle
exists) the exact default action `Open conversation`. The native notification
does not currently identify its source phone profile. Post Apollo already
recognizes this message shape and now classifies it as Social; other legacy
BlueFerry deliveries retain their existing category. Never infer a registered
name from the presently selected phone for an unbound or archived delivery.

The accompanying source adaptation targets that precise upstream revision.
It adds the sender-declared opaque profile UUID from the provider's own
`config.current_profile_id(config.IPHONE_MAC)` at emission, standard
`im.received` for MAP, and Social/Email category for matching actual ANCS
categories. The provider's own startup target is checked against its saved
profile; a newly selected unrelated phone must not label the old daemon's
deliveries. No sender/contact data or MAC is added to the hint. The patch is
review material only, **not applied to any installed BlueFerry**, and is not
a release or trust mechanism.

Post Apollo accepts the profile hint only from the BlueFerry notification
shape, queues one bounded metadata-only resolver, and uses the existing PHONE
nickname owner (the paired exact UUID) or the observed exact Bluetooth alias.
A missing, invalid or mismatched profile stays Phone. The verified local label
is a per-delivery presentation snapshot; the hint itself is not persisted.
Neither name nor hint supplies account identity, reply authority, or a
protected route. No history actions, contacts, message text, or phone state
are accessed by the resolver. This metadata remains sender-declared and is
not an authenticated origin proof.

The isolated private-bus test supplies synthetic provider/BlueZ identity
services and synthetic label-only files to exercise the same actual resolver
and native notification renderer. No real phone or credential is needed.
A production name for future events requires the source-side provider change
in a separately reviewed provider package; legacy events do not retroactively
gain an alias. No install, provider activation, or real notification sending
is included here.

## Live notification reply binding (separate review-only patch)

Apply `notification-reply-binding-v0.9.1.patch` only **after** the existing
notification-profile patch, to exact upstream revision
`77ff1f657aeea08cdb86e32cced865ca88d405ab` (BlueFerry GPL-2.0-or-later;
original upstream author notices and LICENSE remain in the provider source).
The provider's actual MAP notification sink supplies one unpredictable opaque
token in the native hint, and records the returned notification ID against
the exact native handle, profile, current MAP session object and unique
notification-server connection. Only that same current server connection can
resolve the exact ID/token with a fresh challenge through new
`Messages1.ResolveNotificationReply(uss)->s`. The response contains a private
handle binding but no phone number/body; invalid requests return an empty
object. Replaced/closed/expired popups, changed server/MAP session, reused
challenges and unrelated same-UID connections fail. The binding is volatile,
bounded and does not survive daemon restart or become history data.

**This is not a signed or protected authorization receipt.** D-Bus exact
connection and current source consistency alone cannot establish independently
enrolled release/host identity, active human approval, persistent grants or
antirollback. The actual existing `Send` API and native client actions are
unchanged. No automatic send, new reply button, install or activation is
provided by this patch. The native server relay must make its read request on
the same D-Bus connection, not through an arbitrary same-UID command helper.
Current stock Quickshell `NotificationServer` has no exposed generic
same-connection method call; a reviewed native integration plus the protected
owner handoff is still required.

Post Apollo's private `PhoneNotificationBinding.parse_binding` admits only
exact request-bound responses; `PhoneSendConnectionPreparation` now keeps
Social and Notifications purpose scopes distinct and requires a fresh matching
live-card binding and exact provider thread readback before the **future**
protected owner could proceed. Both grants remain CLOSED. The original
provider fixture, source reapplication, main-loop lint and existing signed
Identity host synthetic tests exercise the actual code without a real phone;
hosted private-bus CI additionally exercises the actual provider method's
kernel-derived D-Bus sender, existing API XML and libnotify regressions.
