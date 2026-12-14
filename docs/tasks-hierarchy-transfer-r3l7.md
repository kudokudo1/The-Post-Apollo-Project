# TASKS R3l.7 // Explicit hierarchy transfer
Baseline 7a3978ee5e0d8fa840a18b5b960c0e90a1b53db8. R3l.5 merged; R3l.6 Notes import PR #3896 passed its dedicated regression, awaiting remaining CI and main merge.

## IMPLEMENTATION
Two new explicit fixture-only PROJECTS commands reuse the R3l.5 transaction: transferSubtree moves a selected task or folder and all descendants into a named local destination project's root; deleteProjectToProject requires confirmation and transfers every root into a named destination before removing the empty source catalog entry. Both preserve IDs, descendant placements, folder preferences, task content and Notes provenance; compact source order and append to destination order. One revision and durable history entry.

## VERIFY
Four regression groups exercise folder transfer, nested task transfer, confirmed delete with destination, refusal, stale requests and rollback. CI pending.

## WATCH OUT FOR
Legacy single-task assignment and plain deletion keep their original hierarchy refusal guards. Moving the last subtask requires separate review; no implicit completion change. No transfer to hidden unassigned hierarchy, no automatic deletion, and no native button or drag route introduced here. Cross-project undo remains blocked by existing project-scope history guards; no claim of full recovery semantics. Notes admission remains pending #3896 main integration.

## NEXT
Connect Notes import after #3896 lands; define and verify shared undo scope before native write routing.

## DECISIONS
Explicit destination rather than flatten or silently delete nested records. No production changes, activation or workstation operations.
