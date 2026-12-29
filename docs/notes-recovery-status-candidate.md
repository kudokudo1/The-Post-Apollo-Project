# Notes // status-only recovery observation candidate

**Status:** disposable local reference; Notes Orange foundation. No runtime
mount, no new writer, new credential service, Identity/Connections change,
migration, offsite transfer, backup enrollment, actual key or NAS access.
This is a narrow owner-facing observation seam for eventual shared Sync,
not another Sync or security system.

## Reuse of established ownership

- [N3g Notes JSON writer authority](notes-writer-authority-n3g.md) keeps Notes
  local and authoritative through one cooperative writer marker/flock and
  exact reviewed source digest; `scripts/notes/json_writer_authority.py` and
  `services/hub/NotesJsonWriterBridge.qml`. The SQLite marker/artifact or
  frozen authority refuses JSON access. The status observer uses
  `ownership(initialize=False)`, not `load()` which may initialize.
- [N3e migration rehearsal](notes-record-migration-n3e.md) already validates
  exact source and backup copies, source/model/database SHA, checkpoint
  receipts and independent read-only SQLite reopen. Reuse `inspect()`,
  never `rehearsal()` or `recover_copy()` from the status observer.
- The existing immutable history, branch and witnessed lineage candidates
  prove local candidate integrity against an independently reviewed exact
  tip and separate branch digest. No claim that a verified candidate is the
  actual active notebook. Recovery of a branch remains explicit owner review.
- [TASKS M13q Sync → Recovery](tasks-shared-connections-recovery-status-m13q.md)
  mounts a presentation-only pane with Overview, Map, Review, History and
  Recovery. `TaskRecoveryStatusPolicyM13q.js` allowlists status strings and
  keeps every authority/action false; it uses existing
  `ConnectionsBroker.checkAvailability()` solely for OS keyring presence.
  [C1r Connections inventory](connections-tasks-recovery-visible-field-c1r.md)
  similarly reads the existing owner. This candidate supplies a future
  Notes-specific status observation with the same status-only distinction;
  it changes no TASKS store, pane, broker, registry or shared UI.
- Universal Sign-In's [owner command boundary](cpuplus-universal-signin-intent-v5.md)
  and [host seam](cpuplus-universal-signin-host-seam-v6.md) distinguish
  authenticated owner requests from UI intent and display snapshots.
  Notes status is neither an Identity Center request nor a grant. Never
  infer key unlock, consent, caller identity, secret ownership or remote
  recovery permission from the shared keyring presence check.

## Bounded observations

`observe_json_recovery(root, reviewed_source_sha256, migration_root=None)`

Only a caller-supplied exact prior source SHA or ABSENT and explicit
disposable roots. No discovery of actual shell locations. The existing
noninitializing N3g lock and canonical parser verify the exact current
source. Release the owner lock before independent (potentially costly)
N3e backup inspection, then re-acquire it and compare the exact current
source again. An intervening save causes SOURCE_CHANGED, not a stale
positive status. The first and last exact byte checks do not prove
anti-rollback or an atomic cross-device snapshot.

| Evidence | Sanitized result |
|---|---|
| Missing authority, busy writer, frozen or inconsistent owner | JSON authority/source review status, backup not inspected |
| Exact empty source | JSON_SOURCE_EMPTY |
| Stale reviewed source at acquisition/readback | SOURCE_CHANGED; discard backup result |
| Full N3e verified source hash equals reviewed owner hash | LOCAL_BACKUP_MATCHES_REVIEWED_SOURCE; VERIFIED_CANDIDATE_NOT_ACTIVE |
| Full verified source is from another revision | LOCAL_BACKUP_STALE; VERIFIED_OLDER_CANDIDATE_NOT_ACTIVE |
| Partial N3e backup verified but candidate incomplete | LOCAL_BACKUP_VERIFIED_UNBOUND; RECOVERY_REVIEW. Partial inspection lacks a reported exact source hash, so no matching-current claim |
| Corrupt/missing/unsafe artifacts | LOCAL_BACKUP_UNVERIFIED; RECOVERY_REVIEW |

`observe_candidate_recovery(con, notebook, reviewed_tip, branch_bytes,
reviewed_branch_sha256, checkpoint_id=..., reviewed_checkpoint_sha256=...)`

Caller supplies an idle SQLite query-only disposable connection, exact
reviewed tip and exact branch envelope/digest; no path opens here. Existing
`unpack_branch` and `lineage.review` check actual lineage without synthetic
ancestry. Local plan observations report explicit-review required, conflict
preserved in the supplied branch, already converged, or held/review required.
Never returns proposed content or applies the plan. Optional exact reviewed
composition checkpoint ID and manifest SHA are inspected independently via
the existing immutable history reader. These are separately labeled local
observations, not an atomic multi-object export.

The public status record contains only fixed, allowlisted statuses, schema
version, owner label and booleans, not text/title, folder names, note ID,
notebook scope, paths, content hashes, caller-provided errors, checkpoint
manifest or count. The source/branch/receipt digest inputs remain within
the owner boundary. All grant, key-unlock, capture/decrypt/preview/clear/
restore/write and live-write flags are literal false. Keyring is
NOT_INSPECTED_BY_NOTES; offsite is NOT_ENROLLED. Positive local verification
cannot change these fields.

## Exact offsite evidence path (future owner enrollment, no implementation here)

The accepted local-first strategy also appears in the
[TimeW local/protected cutover boundary](connections/timew-c5-local-to-protected-genesis-quarantine.md)
and [Connections storage-independent trust boundary](connections-c3e-storage-independent-trust-boundary.md):
ordinary data can remain local while developing, while future separate hardware
must be independently administered and freshly enrolled. A NAS mount writable
by the same host/user is not independent custody; local fixture receipts
cannot be promoted into production authorization.

For Notes, the evidence chain starts at the **Notes owner** exact current
source digest, through verified N3e source/backup bytes or exact witnessed
lineage tip, immutable versions/manifests and separately retained branch
envelope digest. A future authorized offsite adapter must bind the exact
owner snapshot/backup identity and its reviewed digest to an independently
verified storage receipt and recovery readback. Do not infer remote presence
or recovery from a copied file, path, keyring availability or local database.
The actual hardware/transport, independent identity and key enrollment,
ciphertext format/key custody, multi-device writer/admission/permission
scope, conflict policy and retention, receipt anti-rollback custody,
revocation, restore destination and operator-approved migration remain
separate owner/security decisions. N3e original JSON byte proof is not
attachment-byte recovery proof; attached media and other external references
require their own existing owner validation. No production backup, transfer,
encryption or real key operation is invoked here.

## Verification

```sh
python3 -B tests/hub/test_notes_recovery_status_candidate.py
```

Real disposable filesystem, source writer/lock and migration attempts,
fresh subprocess status readback, source change between backup inspection
and owner readback, partial/corrupt backup refusal, actual witnessed
SQLite branch/lineage/current/pinned checkpoint observations and stale
tip/envelope/checkpoint, query-only refusal and converged branch. Tests
compare source/backup/database bytes before and after inspection and assert
all authority flags false, no sensitive values in returned status. No actual
user data or personal machine access.
