# AI Connections III.4b // Recipient admission owner interface proposal

**State:** PROPOSED / owner review required / production HOLD.
**Scope:** define evidence responsibilities, not install or authenticate a host, issue identities, or grant resources.
**Predecessors:** [III.2 catalog](ai-connections-catalog-v0.md), [III.4a lifecycle](ai-enrollment-fixture-v0.md), [Phase II observed evidence](../../EVIDENCE/ai-connections-phase-ii-pilot-handoff-20261212.md).
**Baseline:** application main e53c367bd753638183be6c717eeae91a845a7cc8. External Hospital-compatible contributor; live registration unverified.

## 1. Evidence boundaries

An assistant name, MCP clientInfo, model label, browser profile, account label, caller PID, valid TLS connection or local socket is not sufficient to identify a recipient. Authentication of a human account is not authentication of an assistant session; neither authorizes resource disclosure. Avoid a new identity authority: the existing owners must produce and validate facts at their actual boundaries.

| Fact | Proposed evidence producer / owner | What must not substitute |
|---|---|---|
| Installed host identity and generation | Connections C3e/C4b, independently enrolled release and native witness | Same-UID socket, self-selected trust root, CI key |
| Operator and local seat/session | Identity and native seat owner, protected active-seat evidence | Caller-selected user/session string, UI boolean |
| Client origin | Connections transport owner, authenticated channel peer bound to approved client provenance | MCP clientInfo, process name alone, executable filename |
| Recipient principal and audience | Provider/Forest adapter and Identity owner, verified account/tenant or local execution principal and intended destination | Provider label, human account login alone, claimed model name |
| Model identity | Provider or owned runtime evidence, when available; otherwise explicitly UNVERIFIED | Display label, requested model alias, self-report |
| Connection and session lifetime | Host-owned distinct connection/session IDs, transport binding, live host generation | Caller-chosen IDs or resumed conversation as proof |
| Fresh enrollment attempt | Host-issued unpredictable single-use challenge, exact binding and expiry; protected settlement | Test fixture prefix, reusable receipt, caller timestamp |
| Operator authorization | C5 independent exact-scope approval, separate resource release later | Enrollment, generic sign-in, unrelated TASKS/Hospital grants |

A provider may not expose independently verifiable model or conversation identity. Do not promise that it does. A local client identity and external destination are separate claims; a verified local executable does not establish the cloud account behind it. A narrower recipient definition, if technically possible, needs explicit owner and operator review, cannot be silently substituted for a stronger claim, and confers no private-data access by itself. Browser connector, Claude Code stdio, external HTTP and Forest local runtime require separate transport proofs but one common admission contract. No assumption of support, entitlement or authenticated account for any provider.

## 2. Proposed evidence join (not a frozen wire schema)

The protected producer supplies version, domain and audience, issuer/root identifier and approved policy generation, host release and boot/runtime epoch, operator/seat binding, provider/client/principal/audience/model evidence with provenance and individual verification status, connection/session identity, transport peer binding, original attempt ID and challenge, sequence, issuance and expiry. Each value is bound to the same original attempt. Unknown fields, unknown versions, missing required proof, invalid signer, substitution or contradictory evidence fail closed. Do not embed access tokens, provider credentials, note contents or arbitrary owner paths.

Host and transport owners must agree how evidence is authenticated and trust roots independently provisioned. An incoming document cannot declare its own trust root or elevate its assurance. Verify authenticity and policy before treating contents as facts; use the protected host's monotonic deadline and current generation, not the caller's clock. Bind proof to the receiving channel and approved audience; reject cross-purpose, cross-client, cross-connection, cross-session and cross-epoch replay.

Proposed order:
1. Explicit operator enrollment intent creates a fresh host-owned attempt; no data permission.
2. Independently verify protected host, operator/seat, client and transport provenance, and recipient identity facts at their owners. Unavailable evidence remains unavailable.
3. Join the current original attempt, challenge, policy and lifetime in the protected enrollment custodian; consume once, never revive a settled attempt.
4. Publish bounded redacted status through the existing owner-approved status boundary. Until the owner implements that boundary, UI remains UNVERIFIED.
5. Only a separately approved III.5 grant can authorize exact resource acquisition and audience release; revalidate at acquisition and release, not only at enrollment.

The host owner must define settlement and restart/rollback custody before deployment. If acceptance occurred but the acknowledgement was lost, preserve UNKNOWN/HOLD and recover the original attempt; do not silently retry or mint a replacement grant. On disconnect, epoch change, identity change, revocation, expiry or loss of assurance, close the affected session and invalidate dependent permission checks. A new session requires independently fresh evidence. Never claim revocation erased previously released data.

## 3. Owner decisions required

- Connections C3e/C4b: ACCEPT / REVISE / HOLD native witness, authenticated producer/channel, runtime generation, protected attempt custody and recovery. Existing [#1606](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/1606) and [#2119](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/2119) remain separate scope; do not treat their Hospital/TimeW grants as AI grants.
- Identity/native seat: ACCEPT / REVISE / HOLD exact operator identity/seat assertion and client/account/recipient evidence sources. [#1662](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/1662) remains protected.
- C5: ACCEPT / REVISE / HOLD independent enrollment intent versus resource release consent, expiry/revocation and receipt semantics. [#2052](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/2052) is Hospital-specific, not AI permission.
- Provider adapters / Forest: identify supported evidence and limits per transport, account/principal/model/session/audience. No invented provider attestations.
- Notes / Scribes K5: separately review owner-mediated read boundary, resource selection, revision and egress scope. [Knowledge tracker](../../services/knowledge/TRACKER.md) still lists K5 planned.

Each response must name owner, precise source/revision, selected interface/version, trust custody, test evidence and remaining HOLD. No response means pending, not consent. No changes to protected owner files in this PR.

## 4. Acceptance gates

Require independent review of real installed origin and seat, forged/self-selected root refusal, substituted provider/client/principal/model/audience/connection/session/challenge/epoch rejection, stale and replayed receipts, clock and policy changes, loss/replacement and revocation, concurrent claims and restart/rollback settlement. Verify redacted status cannot grant access. Test synthetic first, then disposable native host with owner-approved trust enrollment and no private resource disclosure. No actual provider login or private grant until separate authorized scope. Operator acceptance is distinct from CI and source review.

## 5. Current state and parallel work

III.4a merged #3678, three CI workflows successful. This proposal is documentation only; live authentication and enrollment remain HOLD. Existing ConnectionsRequestStatus hostConnected/hostAuthenticated/canApprove false and closed ConnectionsBrokerPolicy unchanged. No new mock authenticator needed merely to duplicate the fixture.

While owner responses are pending, III.5a may define/test an isolated synthetic resource permission model with no external release, using explicit separate resource/operation/revision/fields/audience/purpose/time scope; no owner runtime integration. Real III.4/III.5 completion remains blocked, not superseded by that work.
