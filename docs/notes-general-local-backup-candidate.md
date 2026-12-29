# Notes // general PC-local capture rehearsal

**Disposable fixture only.** Actual N3g owner lock and snapshot mechanism,
no live CLI/UI route, host capture, NAS access, enrollment, migration,
credential release, restoration, retention or alternate writer. Notes remains
canonical and local-first. This explicitly limited capture covers the
current JSON source bytes, actual owner marker and all captured assets.
No claim of complete history, all branches/composites, or SQLite recovery.

## Explicit review and durable generation

The fixture caller supplies one already-existing private absolute workspace
containing fixed private sibling directories `owner` (actual disposable N3g)
and `pc-backups` (disposable PC target). No arbitrary selected filename or
real mount is accepted; no implicit target/owner initialization. Within the
owner directory, the fixed private receipt registry is created only on
an explicit capture. The fixture's exact generation ID `g-<32 lowercase hex>`
is supplied by the caller; no scan, path fallback, automatic ID allocation,
reuse or retry.

1. Review the already-approved exact current source SHA under the actual
   noninitializing N3g owner lock, giving immutable snapshot size/hash,
   captured inventory digest and actual owner marker hash. Reuse the
   existing bounded activation snapshot builder and exact asset/reference
   validation (normalizing the legacy marker only in transient validation).
2. Derive expected exact owner receipt digest from the review and chosen
   generation ID before capture, for uncertain completion review.
3. Explicitly capture after rechecking the exact review under the owner lock.
   Exclusive generation directory; fsync parent. Write fixed snapshot file
   exclusively and fsync, independent private readback, validate exact full
   snapshot identity, recheck after interruption point.
4. Atomically publish the exact canonical owner receipt in the fixed private
   registry, using the existing owner atomic primitive (exclusive temp,
   fsync, absent preimage check, rename, fsync). Receipt publication is the
   sole commit indicator. Capture uses bounded local IO only under the
   existing N3g lock, no remote wait.
5. Restart: explicitly review one generation and expected owner receipt SHA.
   Read receipt from Notes' own registry (not from the PC replica), release
   owner lock, independently re-open exact artifact, verify all identities,
   recheck owner receipt. Current owner comparison is separate: current
   scope may match, change, be historical or be unreadable. An exact
   retained generation is not invalidated merely by current owner changes.

An interrupted generation with no committed receipt remains uncommitted;
it is never resumed, silently retried, deleted or overwritten. Existing
generation IDs are refused even if interrupted. An uncertain reply after
receipt commit is resolved by explicit exact readback, not recapture.
A failed generation does not affect another verified generation or ordinary
Notes writes. An exact artifact and caller-reviewed digest provide local
integrity evidence, not signature, authenticity, anti-rollback protection
or durable external custody. Safe production target selection and receipt
authority remain separate operator decisions.

The existing N3g attachment preactivation slot and activation receipt are
not changed or used as general storage. This general capture preserves both
legacy and strict current owner markers. The existing mounted status-only
schema remains unchanged and admits none of these new observations.
No protected authority flags are granted; no plaintext, identifiers, paths
or hashes appear in the sanitized observation.

Future scope: real Notes-owned target selection, durable stable notebook and
receipt trust/retention, complete backup scope (separate lineage and
branch/composition coverage), selected recovery target and explicit restore,
protected Apollo NAS enrollment/readback through existing Connections and
Sign-In. The independent destination plan from #5519 remains relevant;
general capture here uses PC-local only and does not require NAS availability.

Run `python3 -B tests/hub/test_notes_general_local_backup_candidate.py`.
Tests cover actual disposable owner/PC readback, marker preservation,
fresh process restart, failures at attempt/artifact/readback/commit
boundaries, mutation just before receipt commit, stale source/asset review,
independent generations, tamper, unavailable target, symlink,
busy owner, and current source damage without discarding the verified backup.
