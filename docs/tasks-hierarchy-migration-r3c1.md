# TASKS R3c.1 // Versioned migration rehearsal
Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live Hospital registration not verified. Starting main c0818e98438f65b60fc57f43295b96589ce4133e. R3b.2 #3574 and R3b.3 #3575 merged; corrected R3b.3 head 72e914d3d03531806808f46688281f1403276aeb, 3/3 workflows, raw logs 28/28 tests and writer/model regressions passed.

## IMPLEMENTATION
Disposable versioned envelope carries normalized legacy v3 document, buckets, placements, candidate revision, monotonic bucket sequence and exact original source SHA-256. Supports v1/v2/v3 legacy input via existing validator and strict field allowlists, including the newer optional noteOrigin. Original ordering is preserved within each project and all tasks begin as roots. No guessed relationships. Reuses M10h duplicate-key tokenizer and refuses unknown record fields rather than silently dropping them. Encoded payload carries a SHA-256 checksum and whole-candidate validation; readback round-trips edited hierarchy. Baseline rollback returns original bytes only if digest and candidate match the unchanged migration baseline. No disk writes, no physical backup or live migration.

## HOW TO USE
CI only. No desktop commands or activation.

## VERIFY
Seven new test groups for legacy compatibility, provenance, round-trip after mutation, invalid input, integrity checks and rollback refusal. Existing 28 hierarchy groups and model/writer inventory rerun. CI pending.

## WATCH OUT FOR
The existing M10d strict migration path does not accept noteOrigin and the M10h model/SQLite v2 do not contain it. R3c.1 preserves it in the legacy-based rehearsal rather than changing or claiming compatibility with those candidates. Future unified schema must include provenance, placement and buckets alongside existing typed custom fields, remote refs and operation journal without losing either family. This envelope is a test format, NOT a sidecar or selected production representation. SHA-256 detects changed bytes, not hostile-writer authentication; string input is not proof of actual file-byte custody. No actual SQLite transaction, source receipt, backup or restart verification yet.

## CHECKLIST
- [x] Verify predecessor merge and CI.
- [x] Rehearse versioned encoding and strict legacy admission.
- [x] Rehearse hierarchy readback and baseline rollback refusal.
- [ ] CI and review.
- [ ] R3c.2 unify schema with existing model and SQLite candidate, synthetic transaction and restart.
- [ ] Physical backup/source admission, migration rollback and operator approval.
- [ ] Native UI integration.

## NEXT
R3c.2: design a versioned extension of the existing record-authoritative SQLite candidate with task provenance, distinct buckets and ordered parent references; test independent readback, atomic mutation, fault rollback and reopen. Do not switch the existing FileView writer or mount a second authority.

## DECISIONS
Exact-source digest, strict legacy allowlists and unchanged-baseline-only rollback are proposed safeguards. No actual backup, migration, storage activation, local changes or new writer.
