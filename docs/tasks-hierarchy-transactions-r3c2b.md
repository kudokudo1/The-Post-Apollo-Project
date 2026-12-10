# TASKS R3c.2b // Persistent bucket lifecycle and subtree movement

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live Hospital staffing not verified. Based on exact #3580 head acb0d3c5f9c5cb2d76ae2a4fe7cf4f5339fed819, 2/2 workflows and raw logs 9/9 SQLite tests, 35/35 hierarchy tests and model/writer regressions passing. #3580 unmerged at preflight. PR targets main; merge predecessor first and recheck overlap.

## IMPLEMENTATION
Test-only transaction extension uses existing R3c2 connection, validation, reconstruction and digest. Supports same-project move/reorder including subtree, bucket create, rename and confirmed empty deletion. Updates specific placement/bucket rows, not task records, custom fields, origins or journal. Revision and digest change together; precommit validation and independent reopen required. No remote-project writes, blocked operation writes, automatic parent conversion, nonempty deletion, or cross-project transfer.

## HOW TO USE
Disposable fixture CI only. No desktop controls.

## VERIFY
Seven new test groups cover lifecycle, catalog compaction, subtree preservation, refusals, cycle rejection, fault rollback and postcommit reconciliation. Existing nine SQLite cases, M10l and sole-writer inventory rerun. CI pending.

## WATCH OUT FOR
This is the bucket and movement slice, not full hierarchy transaction coverage. Task creation/completion/deletion and explicit first/last-subtask conversion still require transactional changes to model rows, sequence, provenance and model revision. Separate model/hierarchy revisions and cross-language parity remain unresolved. No actual source migration, backup, live SQLite activation or power-loss proof.

## CHECKLIST
- [x] Verify predecessor exact head and raw CI.
- [x] Reuse disposable database and persist bucket/move operations.
- [x] Add fault/refusal regressions.
- [ ] CI and predecessor merge.
- [ ] Task record mutations and revision reconciliation.
- [ ] Source migration, backup/recovery, native UI.

## NEXT
R3c.2c: persist task/subtask creation, completion, final-child detachment and confirmed leaf deletion using shared model and hierarchy validation; reconcile revision semantics before migration.

## DECISIONS
No production source changed. Same-project local-only operations, explicit confirmation, no cascade and no implicit parent conversion remain provisional. No local machine changes or production authority.
