# Notes N3e // Migration and recovery rehearsal

## Implementation
A caller supplies legacy JSON bytes and an existing empty private disposable directory. No live path discovery, CLI, automatic migration, or writer admission. The existing JSON file remains authoritative. Reject duplicate keys, unsupported versions, unknown fields and malformed/unencodable input rather than silently losing information. Both legacy copies preserve exact original bytes including formatting; validated records are converted to candidate SQLite schema 2.

Durable checkpoints: STARTED, BACKUP_VERIFIED, CANDIDATE_COMMITTED (SQLite commit; no separate marker), VERIFIED. Every new file is exclusive, mode 0600, fsynced with its directory. The final verification receipt is written only after independent read-only reopen, SQL integrity and FK checks, complete model comparison, index row identity coverage and byte/hash readback. This is not a physical power-loss or adversarial tamper-proof guarantee. Hashes detect changes, not authenticity. The original source supplied to the module is bytes, not a live file path; no proof of concurrent source stability is claimed.

Restart inspection never resumes or changes data. An incomplete, inconsistent or altered candidate stays RECOVERY_REVIEW, with a separate backup-verified flag when supported. A verified backup may be recovered to an exclusive new recovered.json inside the disposable directory, never over a live file. No retry, deletion or fallback. Every disposition explicitly denies live write readiness.

## Verification
Run python3 tests/hub/test_notes_record_migration.py. Actual JS-generated v1-v4 fixtures, file copies, SQLite reopen, abrupt child exit at each phase, corruption and symlink refusal, exclusive recovery export. Tests run on synthetic data only.

## Production integration boundary
The old ApolloHubNotesStore has one FileView writer, synchronous detail/search API, and a compact whole-notebook snapshot. It cannot be redirected to this candidate just by changing a path. Remaining work: paged async editor/catalog adapter (including graph and Hub), durable process-owned authority gate in stage/reload/startup, stale callback fencing, source freeze and exact byte capture, operator-approved backup location, explicit cutover and restart recovery. Before activation, prove only one backend can write across process restart, and preserve source until recovery is accepted. Once SQLite has new commits, old JSON is stale; rollback requires lossless export or explicit retention of newer data, not blindly restoring the original. Native performance/FTS availability, Unicode parity and privacy classification still require qualification.

No live notebook migration or writer switch is authorized or performed here.
