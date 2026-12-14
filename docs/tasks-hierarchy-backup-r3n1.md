# TASKS R3n.1 // Hierarchy-aware online backup and restore-copy rehearsal
Baseline a77dfe04baff1a59a55add1eba9cd0dd5e97fd56. R3m.2 #3905 and R3m.3a #3907 each 11/11 PASS but awaiting merge; this independent change does not edit the native bridge.

## IMPLEMENTATION
Extend the earlier R3c.3 migration custody rehearsal and M10n schema-2 cutover review with schema-3 online backup. SQLite backup API copies WAL-backed committed records and durable shared history to an exclusive independent fixture file. Validate model and hierarchy digest, history anchor/digest and integrity before and after copy. Restore to a third independent file; verify history can undo on that copy without modifying source/backup. Legacy rollback review refuses any post-migration revision/history even after undo.

## VERIFY
Five test groups cover WAL-backed mixed mutations, independent backup and restore history, stale/exclusive paths, corrupt history, interrupted copy and old-JSON rollback refusal. CI pending.

## WATCH OUT FOR
Disposable fixtures only; no live source access, activation, authority change or overwrite. Copy verification is logical record parity, not authenticated custody or hardware power-loss proof. Same-user hostile writers and production writer quiescence/trust remain unresolved; an interrupted copy is evidence, not a resumable or approved backup. Old JSON cannot represent all newer hierarchy/history edits.

## NEXT
Finish native process/Notes editor/recovery integration after pending merges. Separately review production writer handoff, trust and deployment scope before touching real data.
