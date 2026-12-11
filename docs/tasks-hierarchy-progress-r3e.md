# TASKS R3e // Derived progress displays
Base main 88ff596d1d24aa419e5b353ea7b8c3a268333d2d. #3607 merged, 11/11 workflows and raw host 4/4 plus native Qt PASS. External DOC-compatible continuity; live Hospital registration unverified.

## IMPLEMENTATION
Disposable host derives leaf counts during preorder projection of independently reopened SQLite state. Bucket, parent task, project and workspace summaries share the same aggregation. Empty groups have null percent, not complete. QML static measured progress face uses white counts, cyan rail, green fill and Omnitrix completion; no timer, polling or synthetic animation. Floor displayed percentages to avoid showing 100% before full completion. Collapse state affects display only, not counts. Workspace and selected-project summaries shown above list, individual row counts below title. No stored progress counters.

## VERIFY
Extended R3d4 host tests for complete/reopen, first-child conversion, move, empty and reopen readback. Real Qt harness checks review does not change progress, verified apply updates row/parent/project/workspace and collapse preserves totals. Existing native navigation regression reruns. CI pending.

## WATCH OUT FOR
Static visual treatment and compact spacing are provisional. Selected project summary is contextual, not a new project picker. Existing model only represents open/done; archived/canceled/weighted progress policies are not implemented. Actual desktop glow, production migration, async receipts and operator acceptance remain outstanding. No live data access or mount.

## NEXT
R3f isolated native acceptance: standalone preview with synthetic data, explicit no-write-to-live boundary, resize and full control verification; production cutover separately authorized.

## DECISIONS
No independent progress storage, no extra writer or animation timer. Existing leaf-only semantics. No local modifications.
