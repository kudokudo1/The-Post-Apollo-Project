# TASKS R3l.6 // Atomic Notes import
Baseline d3b0e6d04731368b969462bda0b6a08099569e41. #3893 still open, with successful lifecycle test and native regressions pending. Independent main-targeted PR avoids editing its adapter file.

## IMPLEMENTATION
Reuse actual ApolloHubTodoPolicy.importNoteTasks to plan a batch. Inside one existing hierarchy SQLite transaction, append only new unassigned root tasks, their placements and Notes provenance, then update common revision/digest and history. Existing tasks must remain unchanged. Duplicate identity is note ID, original title and occurrence. Independent readback compares exact legacy projection. The fixture is not a production launcher.

## VERIFY
Four groups exercise atomic multi-item transfer, repeated labels, reimport after edit, preservation of existing completion, stale/invalid inputs and rollback at several points. CI pending.

## WATCH OUT FOR
No adapter route or native Notes button connection yet: integrate after #3893 lands. Notes source revision is supplied by the existing transfer batch; independent source authenticity is not proven. Deleting an imported task currently deletes its origin; reimport after deletion follows existing legacy behavior, not a durable tombstone policy. No production data, activation or workstation changes.

## NEXT
Connect the verified import transaction into shared admission after both PRs reach main. Continue hierarchy transfer/disposition and history policy.

## DECISIONS
Reuse legacy policy, preserve identity and completion, one batch per transaction, no stacked PR.
