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
