# TASKS R3l.1 // Shared authority projection rehearsal

Patient: The-Post-Apollo-Project. Room: TASKS. External DOC-compatible, live Hospital registration unverified. Baseline 6c52d088da8474b24f6a2e9006623746034db872.

## IMPLEMENTATION
Read one validated disposable SQLite snapshot, reconstruct the legacy-compatible document using the existing R3c3 projection, and invoke the actual Todo, TODAY and PLANNER JavaScript policies. PROJECTS and Hub field consumers are represented by the corresponding snapshot fields, not mounted native widgets. Revision and digest travel alongside the projections. The view is explicitly non-writable. Models with remote identity, custom fields or remote operations refuse rather than silently dropping them.

## VERIFY
Tests exercise PROJECTS rename/completion, due-date visibility, counts, reopened readback, Notes provenance, stale mutation refusal and hierarchy-only revision changes. CI pending; no native UI integration claimed.

## WATCH OUT FOR
The legacy flat counts are not hierarchy rollups. This rehearsal preserves existing semantics and does not settle the eventual aggregate policy. The current production writer, actual source, security gates and migration remain unchanged. One snapshot is coherent; asynchronous delivery to live consumers and shared write admission remain unverified.

## NEXT
Rehearse native shared snapshot injection and explicit write admission without enabling the production writer. Separately review authority selection, migration and rollback before real activation.

## DECISIONS
Reuse existing projection and transaction code, restrict to representable local synthetic records, no new permanent writer or activation.
