# AI Connections III.5e // Native evidence and Notes owner interface handoff

**Date:** 2026-12-12. **Patient:** The-Post-Apollo-Project. **Room:** External AI access integration. **Staff:** external Hospital-compatible DOC; live registration and local worktree not verified. **State:** interface review / production HOLD.
**Baseline:** [9aefdf24](https://github.com/kudokudo1/The-Post-Apollo-Project/commit/9aefdf24dcd6d8833002eab90e74a14f22c799f6).

## IMPLEMENTATION

III.5d [#3688](https://github.com/kudokudo1/The-Post-Apollo-Project/pull/3688) merged; exact head 8b3edd5949f8542017622f2e4cc8967fd7b0adbf, both workflows successful at prior recheck. Operator pasted actual Claude client reports: one successful notes_read for n1 revision 1, returning id n1, title Synthetic lantern, revision 1, body This is only a synthetic fixture. Two further fresh tool calls both failed with "Synthetic session request refused", without reported field disclosure. Client reported no other tools. First result at 10:18, subsequent failures at 10:19 local time. No raw wire capture, separate local smoke output or server refusal reason supplied. This is operator-reported native interoperability and denial evidence, not cryptographic recipient identity, proof of the reason for denial, or production authorization. Earlier Phase II real-note pilot remains historical; its grant is not reusable.

### Actual source seam

- [Notes store](../services/hub/ApolloHubNotesStore.qml), blob 35954617af9936da1ede51b9e4dbeffad5e84313, lines 69–145: getNote(id) invokes NotesPolicy.detail against the owner-maintained document and storage state; the detached detail is for the local editor, not an authorized external response. searchNotes and snapshot similarly do not grant external access. Saving, reload and pending-document transitions are owner-controlled.
- [JSON writer authority](../scripts/notes/json_writer_authority.py), blob b5564bfb6514f004b81d63475d34195d94f3e422, lines 90–144: load enters ownership(), which may create directory, lock and ownership marker; load returns whole source, not a scoped projection. Do not call it from an external reader as a nonmutating capability or transmit its output to a model.
- [Knowledge tracker](../services/knowledge/TRACKER.md), blob 0736c2ea49c7653de0a9e97c22bec64eaf974e74: K5 owner-mediated retrieval remains planned; K7 Notes references/lifecycle separate.
- [Broker policy](../services/connections/ConnectionsBrokerPolicy.js), blob 808ecaf7b651cadeb71f27ce5d0ccd2d1c376087: closed gate. No positive release.

### Proposed minimum owner interface (review required, not an implemented API)

Keep the Notes service as the sole resource producer; keep Connections as the admission/consent/release consumer. No new notebook reader or broker. Initial live integration target is one explicitly selected note, exact saved revision, exact approved subset of id/title/revision/body, one retrieval, an explicit recipient and purpose, and a bounded deadline chosen at consent. No search, attachments, write, learning, background polling or unrestricted notebook access. This is narrower than the eventual catalog, and does not authorize a trial.

1. Notes owner identifies the existing authoritative snapshot/transaction seam and defines whether its data is current relative to external writes; stale loaded state must not silently pass as current. Selection/review binds exact note identity and revision plus content/source commitment as needed for freshness. A reviewed change requires a new grant. No unsaved editor data.
2. Protected Connections owner validates independently authenticated recipient/session/seat, exact approval and original request before requesting acquisition. No caller-supplied grant object or tool description is authority.
3. Notes owner checks approved resource identity, revision and current ready state, makes only the approved field projection within its own boundary, and returns bounded result or generic denial through an owner-approved private channel. Loading/saving/error/unsupported/recovery, missing resource or changed revision must not leak content. No automatic reload/initialization to satisfy an external request. Producer must specify representation and bounds, not reuse a copied validator.
4. Connections owner revalidates current approval and recipient immediately before release; atomically enforce original one-use settlement relative to external egress, or hold if the real custodian cannot provide that guarantee. Local acquisition and external release are distinct. A disconnect or uncertain delivery cannot mint a replacement permission. Previously released data cannot be recalled.
5. Audit metadata only: original attempt/receipt, bounded scope identifier, outcome and timing with owner-approved redaction; no body, private title, credentials or raw notebook in logs or coordination threads.

Required owner response: ACCEPT / REVISE / NOT YET AVAILABLE, precise source/revision and responsible custodian, freshness semantics, request/reply bounds, original attempt and release fencing, test evidence and remaining HOLD. Existing owner review [#3681](https://github.com/kudokudo1/The-Post-Apollo-Project/issues/3681) is the coordination thread; no duplicate sign-off or ownership transfer.

## HOW TO USE

No new operator action or installed feature. Close disposable Claude session if still open. Do not rerun a consumed grant. Existing CPU++ AI Connections preview stays nonauthorizing.

## VERIFY

Main rechecked at baseline above; #3681 open, zero responses at inspection. Existing C5 Hospital-specific #2052, C3e #2119/#1606, Identity #1662 remain separate protected lanes. Their recorded work is not a generic AI approval. Existing owner checkpoints still describe protected origin/custody and original-operation settlement gaps. This document introduces no executable changes and no new runtime verification.

## WATCH OUT FOR

The local editor getter is not a protected service endpoint. A hash, resource revision, account login, caller label or synthetic enrollment is not permission. Do not create a parallel direct reader, promote the synthetic fixture or expose live content merely to demonstrate interoperability. No protected owner files, keys, production controls, local machine or existing grants changed.

## CHECKLIST

- [x] Preserve native III.5d operator evidence and limitations.
- [x] Inspect Notes and current ownership boundary; identify minimum integration seam.
- [ ] Notes owner confirms actual read/selection/freshness producer and tests.
- [ ] C3e/C4b, Identity, recipient and C5 owners confirm independently verified admission and release custody.
- [ ] Integrate approved real seam; disposable non-private data tests including wrong revision/field, concurrent save, stale response, revocation, expiry, duplicate/restart/lost acknowledgement, external egress denial.
- [ ] Separately authorize any real data trial; independent review and operator acceptance.

## NEXT

Obtain specific owner answers on #3681, then implement only approved owner-side and consumer interfaces. No more synthetic provider authentication or direct file pilots solely to manufacture progress. Additional providers and Forest integrations remain separate subsequent gates.

## DECISIONS

Preserve one Connections infrastructure and original resource ownership. Production remains HOLD. The interface proposal above is not canonical policy, approval, or a live Hospital record. Final acceptance remains with the operator.
