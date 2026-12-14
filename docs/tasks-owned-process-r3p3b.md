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

## Native service connection (R3p.4a)
R3p.3b #3927 merged 26/26 workflows, including actual owner contention/death/restart tests. Baseline 13926abd52ca1d4ee686d8031e78a31ed8faa5d1. Revalidated changed-path blobs after the concurrent merge. Use one service-located native bridge; old native tests import the same component. Owned mode has an explicit reviewed identity, a distinct CI-only launch command targeting the dedicated owned process and no fallback to the former fixture host. The existing actual Notes/HUB/history smoke runs in its default mode, and also runs against a freshly migrated disposable JSON source through the owned process, adding a real PROJECTS folder edit. Independent final DB and original JSON/backup checks, and an explicit fresh owner launch after native shell exit, are required. Owned-mode interruption inspection/readmission UI remains disabled rather than using the incompatible old fixture recovery command. Production singleton and actual workstation source remain untouched. CI pending.
