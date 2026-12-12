# AI Connections III.5a // Exact one-note permission rehearsal

**State:** isolated synthetic fixture; real permissions, owner access and external release HOLD.
**Scope:** first Claude vertical slice, one exact Notes revision, one read projection; no list/search, collection or write authority.
**Ownership:** Notes remains source owner, Connections/C5 controls admission and consent, Identity/transport owners verify recipient. [III.4b](ai-recipient-admission-v0.md), [owner issue #3681](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/3681).

## Mechanism

[Fixture](../../services/connections/ai_note_permission_fixture.py) reuses the III.4a synthetic enrollment state. Harness selection binds one fixture grant ID, full enrollment binding, exact note ID and revision, canonical content fingerprint, ordered exact field subset, fixture audience, read purpose, operation and deadline. The 120000 ms maximum is a test bound only. The audience and purpose are synthetic labels, not verified external recipient or provider-use restrictions.

READY -> RESERVED -> STAGED -> SPENT. Reserve before acquisition; the synthetic owner is a constant two-record tuple. Stage validates the current record fingerprint and returns no content. Release rechecks latest supplied enrollment, time, exact scope and content fingerprint, marks SPENT, and returns only selected synthetic fields locally. No external send. Revocation before release, expiration, session loss, substitution, invalid order and changed record close the current attempt. Terminal states cannot reopen when the harness retains latest state. Revocation after SPENT cannot erase a projection.

Only the synthetic fixture uses positive intermediate states. Every decision remains REFUSED, and display always marks simulation and live authorization false. No installed module imports, no service startup, no real note access, no persistent data, no credentials, no transport. No claim of durable one-use settlement, race-safe release, provider enforcement, or hostile process isolation: old immutable copies and fabricated objects can exist in a test harness. Production must independently prove consent, source authority, recipient and currentness, durable reservation/settlement, release barrier and UNKNOWN/HOLD recovery. Do not wire this directly into the live broker.

## Verification

Eight offline test methods: exact field projection, excluded sentinel, scope mismatches, issuance constraints, revocation/expiry/clock regression, full recipient binding and session loss, record changes and transition order, no application I/O or real positive decisions. Run python3 -I -B tests/components/test_ai_note_permission_fixture.py in a disposable checkout. CI and native acceptance separate.

## Next

III.5b: isolated operator-facing permission preview using synthetic data, explicitly unable to grant or send real information. Prefer first one-note Claude workflow over provider expansion. III.4c/III.5 live activation remain blocked pending owner agreement and protected runtime.
