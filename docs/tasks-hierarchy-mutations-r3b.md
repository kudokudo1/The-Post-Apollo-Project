# TASKS R3b // Hierarchy mutation contract (rehearsal)
Patient: The-Post-Apollo-Project. External Hospital-compatible DOC; live staffing and ownership transfer not verified. Stacked on R3a #3565, exact head b748f03d3d7c28f16a38e7b9f7f84c02fea7f6ab, CI 2/2 and seven tests passing.

## IMPLEMENTATION
The existing v3 records own identities, editable content, project membership and completion. M10h unified model v2 strictly enumerates fields, and M10l SQLite schema v2 reconstructs and hashes that model. Neither can silently accept new hierarchy fields. R3b is a disposable immutable candidate contract, not a storage schema. It adds an expected revision check to moves, leaf completion and explicit confirmed leaf deletion. A move retains all descendants, validates the entire result with R3a and refuses cross-project edges. A group cannot be marked complete independently. No automatic cascade, conversion into a group, or conversion back to a leaf. These ambiguous transitions return review-required reasons. No actual revision receipt or writer admission implied.

## Record design proposal
Projects retain existing p identities; tasks retain t identities. Distinct organizational buckets should have separate stable identities and explicit kind, so an empty bucket is not an actionable task and an actionable parent can be distinguished from a container. Proposed persistence: one versioned authoritative envelope/transaction with parent reference and sibling order; no separate sidecar writer. SQLite migration must extend both strict model and SQL reconstruction/checksum together, with source revision, verified backup, readback and rollback. Notes import must retain origin identities and use that same transaction. No format chosen or migrated here. Current fixture uses R3a task-parent edges only; it does not implement distinct buckets, ordering, project nesting or import.

## HOW TO USE
CI only. No desktop controls or activation.

## VERIFY
Test move, detach, subtree move, cycle, stale revision, project boundary, explicit delete, last-child refusal and derived progress. Re-run R3a, M10h and M11d. Exact-head R3b CI pending.

## WATCH OUT FOR
Expected revision is an in-memory test integer, not a durable or authenticated claim. Existing sibling order is not yet a persisted contract. Refusal of first/last-child conversion is intentionally conservative pending operator choice. No canceled/blocked/archived/weighted policy chosen.

## CHECKLIST
- [x] Verify R3a exact-head logs.
- [x] Reconcile strict model/SQLite boundary and preserve existing source.
- [x] Implement disposable mutation candidates and refusal tests.
- [ ] CI and operator semantic review.
- [ ] Distinct buckets, sibling ordering and explicit conversion policy.
- [ ] Versioned persistence, migration and native UI.

## NEXT
R3b continuation: separate bucket identity and ordering rehearsal, then R3c migration/readback. Operator must decide whether a task with subtasks is itself actionable and whether empty buckets are retained. Keep the existing single writer.

## DECISIONS
No live changes, migration, extra writer, Connections grant, merge or activation. Conservative conversion refusal and same-project moves are provisional.
