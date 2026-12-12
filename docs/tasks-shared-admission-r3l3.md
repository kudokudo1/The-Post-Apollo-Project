# TASKS R3l.3 // Initial shared mutation admission

Patient: The-Post-Apollo-Project. Room: TASKS. External DOC-compatible. Stacked on #3707 exact head eabc4af8bc2562d1b4689d88959346bbff60723f, 3/3 CI and raw native readback PASS. #3706 and #3707 remain unmerged.

## IMPLEMENTATION
Disposable Python admission adapter routes Hub add, rename, explicit completion and confirmed leaf removal, plus Planner add, through the existing hierarchy transactions. PROJECTS commands reuse DirectHost. All accepted operations share revision, digest, transaction and history. Unassigned task creation preserves the existing Hub/Planner add contract. Unsupported routes, stale baseline, unconfirmed removal and derived parent completion refuse. No production API, IPC change, or new storage.

## VERIFY
Four new regression groups exercise cross-client revision progression, stale client refusal, Notes provenance, readback, unsupported route and hierarchy safety, and cross-scope undo refusal. CI pending.

## WATCH OUT FOR
Planner scheduling details, task details, project lifecycle/assignment and Notes imports are not admitted yet. Add alone does not schedule a date. Adapter is synthetic, not native transport integration or a trusted authorization mechanism. Existing history is global with project-scoped undo; an unrelated write must not be undone by PROJECTS, and the current top history entry can block that undo. History policy requires separate review. No live data, production activation or merge.

## NEXT
Extend transactional mutation coverage for task details and scheduling before native shared write admission. Keep unsupported operations fail closed until each is verified. Resolve history scope semantics separately.

## DECISIONS
Reuse existing transactions and history rather than introducing another database or writer. Explicitly refuse unsupported methods; do not fake full mutation parity.
