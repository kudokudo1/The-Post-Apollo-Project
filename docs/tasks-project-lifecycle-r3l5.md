# TASKS R3l.5 // Shared project lifecycle
Baseline d3b0e6d04731368b969462bda0b6a08099569e41; #3892 merged to main and 9/9 workflows passed. Restored R3l.3 files confirmed present.

## IMPLEMENTATION
Add PROJECTS create/rename/delete/assign routes through the existing hierarchy database, atomic revision/digest and durable history. Flat confirmed deletion unassigns tasks without deleting task records or Notes origin. Independent readback and rollback checks. Single-root leaf assignment preserves task identity and compacts sibling order.

## VERIFY
Four regression groups: lifecycle and IDs, hierarchy/confirmation refusal, stale/rollback, transfer of a root with Notes provenance. CI pending.

## WATCH OUT FOR
Nested/group assignment and deletion of projects containing folders or subtasks refuse rather than silently flatten or hide a hierarchy. Explicit subtree transfer and folder disposition need a separate operation/decision. Global recovery remains project-scoped at the UI; project catalog undo is not exposed. Synthetic fixture only; production buttons and storage unchanged.

## NEXT
Notes imports through common authority; explicit hierarchy transfer/disposition and shared history decisions before full native write integration.

## DECISIONS
Reuse existing DB and journal, local flat semantics, no data loss by implicit hierarchy conversion, main-targeted PR.
