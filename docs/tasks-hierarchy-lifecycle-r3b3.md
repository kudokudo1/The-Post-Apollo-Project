# TASKS R3b.3 // Bucket lifecycle and parent conversion rehearsal

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live Hospital registration not verified. R3b.2 #3574 exact head 5e5935685a092a44555f0f28a12862140f653deb: three successful workflows, 21/21 combined hierarchy tests, existing unified model and single-writer regressions passed. Branch based on that exact head; PR targets main to avoid losing work in another stacked merge. Merge #3574 first and recheck overlap.

## IMPLEMENTATION
Test-only lifecycle policy adds stable bucket creation, rename, confirmed empty deletion, explicit first subtask creation and explicit final-subtask detachment. New bucket IDs advance monotonically. Empty buckets remain outside the completion denominator. Nonempty deletion refuses without cascade. First child creation uses the existing legacy policy and project assignment; parent record stays unchanged, derived completion comes from its child. Final-child detachment requires an explicit parentDone boolean and confirmation, promotes child immediately after former parent within the same sibling group, and retains child content and identity. Candidate revision advances once per successful operation. R3b.2 projection validates the whole candidate; no persisted writes.

## HOW TO USE
CI only; no desktop changes.

## VERIFY
Seven lifecycle test groups plus 21 earlier hierarchy groups and existing model/writer regressions. Exact-head results pending.

## WATCH OUT FOR
Proposed leaf-only semantics can change the denominator when converting a parent to a standalone task. No automatic choice of parent completion. First child creation and final child detachment are covered; moving an existing task into a newly converted group, deletion of final child, nonempty bucket dissolution, cross-project transfer, nested projects and other status/weight semantics remain outside this rehearsal. Existing task policy has bounded record capacity and no durable revision. No production storage admission, no authenticated revision, no final schema selection.

## CHECKLIST
- [x] Verify R3b.2 logs and continuity.
- [x] Rehearse bucket lifecycle and explicit parent conversion.
- [x] Add synthetic regression suite.
- [ ] CI and semantic acceptance.
- [ ] R3c versioned storage migration, rollback and independent readback.
- [ ] Native hierarchy UI and progress displays.

## NEXT
R3c.1: design a versioned authoritative representation that preserves all legacy records, note provenance, existing model fields and hierarchy placement; test migration refusal, round-trip, and rollback before any production writer change.

## DECISIONS
No cascade. Empty bucket deletion requires confirmation. First-subtask creation requires confirmation; last-subtask detachment requires an explicit parent completion choice. These are proposed safety semantics, not final operator acceptance. No production files or local machine modified.
