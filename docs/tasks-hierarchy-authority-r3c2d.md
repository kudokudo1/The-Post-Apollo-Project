# TASKS R3c.2d // Unified authority revision and projection parity

Patient: The-Post-Apollo-Project. External DOC-compatible continuity, live Hospital registration unverified. Main e7aac4adb8373b44af60ea6c16104c799566234c. #3580/#3582/#3585 merged; #3585 exact head f098b0f2d08162810bfae78f2c04ea2bb578189f, 2/2 workflows and raw logs 23/23 SQLite tests passing.

## IMPLEMENTATION
Disposable schema-3 fixture now requires model and hierarchy revision equality. All reorder, bucket and task operations increment the same logical revision and update both metadata copies and digests in one SQLite transaction. Existing journal revision values remain unchanged. Initial fixture must supply equal revisions; divergent older disposable candidates refuse rather than auto-upgrade. Shared synthetic oracle invokes actual R3b2 JavaScript projection against the reconstructed legacy-compatible model, compared with an independent Python rollup. Tests cover mixed transaction sequencing, progress, ordering, stale revision, cycle and depth boundary.

## VERIFY
Four new test groups and all 23 SQLite regressions scheduled; CI pending. This is bounded projection parity, not exhaustive mutation or language parity.

## WATCH OUT FOR
Existing schema-3 fixtures with divergent revisions are intentionally rejected. No migration of existing candidate DBs. Provenance deletion/reimport remains unresolved: current test deletes origin with leaf; durable tombstones require a separate retention decision and are not silently introduced. Remote operations remain disabled. No actual production writer or live data changed.

## NEXT
R3c.3: exact source backup, readback, migration and recovery rehearsal. Reconcile legacy-to-unified model fields and provenance before any live cutover. Native UI and operator acceptance remain gated.

## DECISIONS
One logical authority revision, retained duplicated metadata for compatibility, fail closed on divergence. No production activation or local machine changes.
