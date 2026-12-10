# TASKS R3b.2 // Bucket identity and sibling order rehearsal

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live Hospital registration not verified. Starting main 0085f4c0aeb00fe2a8edc66e40fcc53196edf3d3. R3a #3565 merged to main; R3b #3570 merged into the R3a branch, not main. Four R3b files copied verbatim from merge 616f245543062691913cc4fda4c7b6bcc901c1e3 after confirming main lacked them. R3b CI raw logs: 14/14 tests and existing model/writer inventory PASS.

## IMPLEMENTATION
Disposable candidate uses existing task/project IDs, separate b-prefixed bucket IDs and explicit placement per node (parentId, position). The synthetic envelope is not a storage sidecar. Root sibling groups are scoped by existing project; nested siblings are scoped by parent. Positions are contiguous zero-based and must be unique. Empty buckets remain containers, have no eligible leaves and return null progress. Moving a subtree preserves records and descendants, compacts old order, inserts at explicit destination index and advances revision. Cross-project moves, cycles, malformed placements, implicit task group conversion and last-child task conversion are refused. Buckets cannot be nested under tasks in this proposal. All operations remain writeReady:false.

## HOW TO USE
CI-only synthetic test. No desktop controls or live migration.

## VERIFY
Seven new test groups plus R3a/R3b and existing model/writer inventory. CI pending.

## WATCH OUT FOR
This is not a final record schema, SQLite migration, bucket creation/deletion UI or task hierarchy activation. Bucket identifiers and order representation are proposals. No nested projects or cross-project subtree transfer. Separate existing unified model and SQLite candidates need synchronized versioning, revision and checksum changes. Do not persist this envelope to a second file.

## CHECKLIST
- [x] Recover R3b continuity.
- [x] Distinguish empty buckets from tasks.
- [x] Validate stable identities, placement and order.
- [x] Rehearse reorder and subtree moves.
- [ ] CI and operator review.
- [ ] Bucket creation/rename/confirmed removal and conversion rules.
- [ ] Storage migration rehearsal and native UI.

## NEXT
R3b.3: complete bucket lifecycle and explicit group conversion rules; then R3c persistence/migration with a single authoritative transaction and reversible readback.

## DECISIONS
Provisional same-project hierarchy, no bucket under task, eight-edge depth, contiguous sibling positions, no independent completion for non-leaf tasks. No live data or writer changes.
