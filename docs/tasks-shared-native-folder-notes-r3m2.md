# TASKS R3m.2 // Shared native folder and Notes admission

Baseline a77dfe04baff1a59a55add1eba9cd0dd5e97fd56; #3902 merged, native R3m.1 success confirmed by job 151481819630. Hub foundation job 151481819100 failed solely at its obsolete storeState literal assertion, updated here to require actual incoming snapshot state.

## IMPLEMENTATION
Extend existing native fixture process, not a second writer. Named p1 folder editor uses the same admission transaction and correlated receipt as Hub, Projects and Planner. Notes-compatible facade calls the existing atomic import route and exposes storage state and confirmed import counts. Native smoke adds folder move and Notes import after Hub completion, then retains refused group completion lock and independent DB readback.

## VERIFY
CI pending. Native smoke uses actual folder submission handler and Notes facade directly; it does not mount or drive the Notes editor's saved-note UI. The test fixture is deliberately bound to p1; project selection/deletion and full native recovery review are not implemented by this facade. Existing Hub foundation ownership/no-I/O assertions retained.

## WATCH OUT FOR
No production storage activation; no workstation changes. The folder facade is still a fixture, and busy writes from another surface refuse rather than queue. Global recovery native review and uncertain-write reconciliation remain open.

## NEXT
Native global recovery preview and execution, real Notes editor transfer handler, dynamic folder binding, production authority selection and migration.
