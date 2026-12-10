# TASKS R3c.2 // SQLite hierarchy persistence rehearsal

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live Hospital registration not verified. Starting main 852a5c0c1c7f93a3395fdc589cbaca793e2e0528. R3c.1 #3578 merged; exact head 37eaac17a0db6e9674abaeffd34b7b3ea1580cd6, 4/4 workflows and raw logs 35/35 tests passing.

## IMPLEMENTATION
Test-only schema-3 database in an explicitly supplied private fixture directory. Reuses M10l schema-2 model tables, existing validator, insert and reconstruction functions, retaining typed custom fields, remote reference shapes and operation journal. Additional tables store distinct buckets, task Notes provenance, parent/sibling placement and hierarchy metadata. One database and one transaction; no filesystem sidecar. Model revision and hierarchy revision remain distinct in this rehearsal, and the whole-state digest covers both. Initialization is fresh-file-only. Same-parent local reorder uses BEGIN IMMEDIATE, expected hierarchy revision and whole-state digest, updates positions, verifies reconstructed state, commits and independently reopens. Blocked remote operations and remote project reorder are refused. No network dispatch.

## HOW TO USE
CI-only Python test suite, no desktop launch or installation.

## VERIFY
Nine new test cases cover actual SQLite reopen, preservation of existing model and provenance, ordering, precommit fault rollback, postcommit uncertainty and stale retry, invalid hierarchy admission, corruption, no implicit file creation/replacement, blocked operations. Existing 35 hierarchy tests and M10l/writer regressions rerun. CI pending.

## WATCH OUT FOR
Fresh synthetic DB only, no existing SQLite v2 upgrade, real JSON migration, live backup or source custody. Faults are injected exceptions, not power loss or native crash. Same-parent reorder only; cross-parent mutation, lifecycle, progress parity, unified revision policy and JS/Python validator parity need subsequent work. Separate hierarchy revision is provisional; hashes are integrity checks, not authentication. Existing production FileView remains sole writer.

## CHECKLIST
- [x] Verify prior merge and raw CI.
- [x] Preserve existing model fields and add hierarchy tables in disposable schema.
- [x] Add transactional reorder/reopen and refusal tests.
- [ ] CI review.
- [ ] R3c.2 continuation: cross-language parity, full hierarchy mutation transactions and unified revision contract.
- [ ] R3c.3: exact source backup, migration and recovery rehearsal.
- [ ] Production activation approval and native interface.

## DECISIONS
Schema 3 is a test candidate, not a selected production migration. No changes to production source, permissions, writer, local machine or actual records.
