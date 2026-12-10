# TASKS R3c.3 // Source backup and migration rehearsal

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live registration unverified. Main 7f3ab9f1126eb2705b5940c2359ef6c71b4b29ed. #3586 merged with 5/5 workflows and raw logs 27/27 SQLite/parity tests.

## IMPLEMENTATION
Disposable private fixture directory only. Strict legacy v1/v2/v3 migration oracle reuses the existing legacy and unified model validators, maps records to NORMAL projects, carries Notes origin in normalized SQL rows, preserves original ordering within project and does not infer remote identity. Exact UTF-8 bytes are hashed before admission; source, backup, fresh SQLite database and receipt remain separate. Exclusive private backup creation, fsync file and directory, readback, source recheck, database reopen and normalized record equality precede receipt. Recovery creates a separate exact-byte copy only; refuses a newer or invalid candidate database, mismatch or existing destination. Source is never overwritten. Interrupted backup/database phases retain evidence and do not automatically resume.

## VERIFY
Eight test groups cover three source versions, stale and invalid inputs, interruption after backup/database, newer database refusal, corruption, exclusive paths and symlink rejection. CI pending.

## WATCH OUT FOR
This is not a live freeze, production backup, atomic cutover or crash/power-loss proof. Same-UID hostile races and source mutation between checks are not eliminated. Receipt is test evidence, not authenticated custody. Recovery copies do not change authority. Source format limitations and any unsupported legacy fields fail closed. No existing experimental SQLite upgrade. Production owner admission, migration activation, rollback authority, provenance retention and full native verification remain open.

## NEXT
R3d.1 can start an isolated native hierarchy UI rehearsal using synthetic fixture data; production integration remains gated by a separately reviewed migration and owner admission contract. Finish source custody and real cutover only with operator authorization.

## DECISIONS
Exclusive new files, unchanged-baseline recovery and no automatic retry. No production source or local machine modified.
