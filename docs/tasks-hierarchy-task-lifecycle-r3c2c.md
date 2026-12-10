# TASKS R3c.2c // Persistent task lifecycle

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; no live registration asserted. Based on #3582 exact head ad8b5a81bf257ee3adaefa61db013bad07283997, 3/3 workflows and raw logs 7/7 new and 9/9 prior SQLite cases passing. #3580 and #3582 remain open at preflight; this PR targets main, merge predecessors first.

## IMPLEMENTATION
Disposable schema-3 transaction uses existing connection, validator, readback and model tables. Create root or nested task with stable ID; explicit confirmation for first child; complete leaf only; confirmed leaf deletion removes its placement and provenance together; explicit final-child detachment promotes child after parent and requires parent completion choice. Model and hierarchy revision advance together for these task operations, model hash and whole-state digest updated within one transaction. Existing remote journal and custom fields preserved. Stale baseline, blocked journal, remote project changes, implicit conversion and cascading deletion refused. Independent reopen confirms committed state.

## HOW TO USE
CI-only, no desktop activation.

## VERIFY
Seven new lifecycle cases; prior sixteen SQLite cases, M10l and writer inventory rerun. CI pending.

## WATCH OUT FOR
Deleting a provenance-bearing task removes its origin association; future reimport behavior and retention need operator review. Separate hierarchy-only/model revision semantics remain provisional; a unified revision contract and JS/Python parity remain open. No generic edit, nested project, cross-project move or production migration here. Injected exceptions are not physical crash proof.

## CHECKLIST
- [x] Verify predecessor CI.
- [x] Rehearse atomic task/placement lifecycle.
- [x] Add failure and stale retry tests.
- [ ] Exact-head CI and merge continuity.
- [ ] Unified revision and cross-language parity.
- [ ] Physical source backup and migration rehearsal.
- [ ] Native UI and acceptance.

## NEXT
R3c.2d: establish unified authority revision and parity between JS hierarchy semantics and SQLite operations, including provenance deletion policy. Then R3c.3 source backup and recovery.

## DECISIONS
No production writer changes, live data, local machine, or remote actions. Conservative lifecycle policies remain provisional.
