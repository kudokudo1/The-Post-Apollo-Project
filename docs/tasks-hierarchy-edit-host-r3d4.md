# TASKS R3d.4 // Disposable edit transaction host
Based on exact #3603 head 3c4972d8127dc241eba06c532f459721e637427a. #3602 5/5 and #3603 9/9 workflows passed; both open at preflight. Target main; merge predecessors first. External DOC-compatible continuity, live Hospital registration unverified.

## IMPLEMENTATION
Test-only host owns a private TemporaryDirectory and initializes actual SQLite candidate. Projects verified state into preorder rows; review captures revision/digest and deep-copied request; explicit APPLY FIXTURE consumes once and executes existing transaction API, reopens and verifies revision/digest. Selection and draft invalidation cancel pending review. Harness mounts actual hierarchy and contextual panes, uses shared controls, no production mount. Existing contextual pane gets object names only for native tests.

## VERIFY
Three host test groups and native Qt pointer review/apply rename/readback plus selection cancellation. CI pending.

## WATCH OUT FOR
Fixture host uses synthetic time; no production permission or source custody. Review does not grant authority; transaction policy revalidates. Contextual movement, completion, task rename and detachment remain outstanding. Host applies synchronously only in test; production requires async receipt and draft preservation contract. No actual user data.

## NEXT
Complete contextual operation coverage, then progress display and native acceptance. Production migration and activation remain separately gated.

## DECISIONS
Separate review and apply, no automatic writes or retries. No local changes.
