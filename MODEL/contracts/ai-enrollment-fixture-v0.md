# AI Connections III.4a // synthetic enrollment lifecycle

**State:** offline candidate, no authentication, real enrollment or production permission.
**Ownership:** existing Identity owner authenticates identities; Universal Connections owners admit connections and issue policy-bound grants; source owners mediate resources. This fixture does not implement or replace those authorities.
**Evidence:** [Phase II pilot handoff](../../EVIDENCE/ai-connections-phase-ii-pilot-handoff-20261212.md), [III.2 catalog](ai-connections-catalog-v0.md), [III.3 panel #3677](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3677).

The prior Claude pilot demonstrated process-bound access, not authenticated provider/account/model identity. The passive UI continues to report unverified live enrollment. The existing ConnectionsRequestStatus hostAuthenticated/canApprove remain false. Existing broker remains closed.

## Rehearsal

[ai_enrollment_fixture.py](../../services/connections/ai_enrollment_fixture.py) is a pure, synthetic lifecycle model. Every identifier except the provider category must be fixture-prefixed. The binding keeps provider, client, principal, connection, model, session, host epoch, attempt and challenge distinct. Challenge is only a synthetic binding label, not a nonce issuer or cryptographic proof. No credentials or cryptography are implemented.

WAITING -> SIMULATED_BOUND -> CLOSED. Exact binding and ordered next sequence are required. Simulated proof/observation events are harness inputs only. Revocation, loss, replacement, denial, mismatch, unexpected sequence, invalid transition, deadline or monotonic regression closes the attempt. Terminal state is sticky when the latest returned state is retained. Independent attempts do not mutate one another. Test ticks are explicitly supplied; the maximum fixture window of 300000 milliseconds is an experimental bound, not a product grant policy.

The returned display is explicitly simulated, liveAuthenticated=false, enrollmentEnabled=false, grantsEnabled=false and access HOLD in every state. All decisions are REFUSED. No actual transport, event verification, dispatcher, clock reads, provider probes, owner calls, storage or activation. The immutable state is not durable anti-replay storage: stale copies and new fixture creation are possible in the harness. Production must own attempt issuance, monotonic time, one-use settlement and durable revocation independently.

## Existing dependency holds

- [#1662](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/1662): Identity owner command/status and protected origin; personal sign-in not an AI resource grant.
- [#1606](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/1606): installed-host provenance evidence, not equivalent to recipient authentication.
- [#2052](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/2052): protected C5 human consent and distinct scope work, not reusable AI permission.

III.4b must agree the owner-controlled attestation input and verified recipient identity, including actual cloud account/model/transport limitations, before any installed enrollment. III.5 separately requires owner retrieval and exact disclosure grants. No protected socket reuse, key duplication, UI-generated proof or reuse of Hospital/TASKS/Identity grants.

## Verification

Run python3 -I -B tests/components/test_ai_enrollment_fixture.py in a disposable checkout. Eight methods cover invalid identities, simulated binding, all nine binding dimensions, replay and ordering, terminal events, deadline/regression, independent attempts, no positive decision and guarded application I/O. Dedicated CI only; no native authentication claim. III.4 remains incomplete after this fixture.
