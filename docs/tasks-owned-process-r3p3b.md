# TASKS R3p.3b // Dedicated process owner
Baseline 8015a0fd1244c87a9998f1f8c81afc286ac23d9b; #3924 merged 23/23.

## IMPLEMENTATION
Move the existing M10p owner implementation and private file/observation helpers into task_records with fixture compatibility imports. The dedicated service candidate consumes a completed R3n.2 handoff, holds the same OS lock for the session, verifies frozen JSON and both backups, checks exact reviewed database/history identity, persists test-only SQLite phase, and routes real mutations/reviews through the existing service protocol. Every operation rechecks owner epoch, source and history. No new legacy write path. Process death drops the lock but not the review requirement; a new owner always enters recovery review before explicit fresh admission.

## VERIFY
Two actual process tests cover lock contention, unconfirmed/stale review denial, abrupt process death, new session against exact observed state, independent writes and immutable legacy bytes, changed frozen source refusal and disabled launch. Existing handoff, recovery and native regressions rerun. CI pending.

## WATCH OUT FOR
The process is a dedicated service-located candidate, not a production authorized host. Its only entry is CI rehearsal against a private R3L3 marker, existing handoff receipt and existing test database names. Test review inputs do not authenticate people or trusted executable identity. Advisory locking cannot exclude unrelated same-UID programs, and source checks at boundaries cannot provide cross-file atomicity. It does not yet implement a production activation record, actual FileView quiescence or host provenance. No real data, local installation or activation.

## NEXT
Native adapter connection to this owned session, then exact production path, trust/installation and freeze/migration review. Production authorization remains a separate operator decision; no environment toggle enables it.
