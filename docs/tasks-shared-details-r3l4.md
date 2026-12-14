# TASKS R3l.4 // Shared details and scheduling

Baseline dcedfd85c33f6108d7af0165210475c9ef57e718. #3708 was merged into its dependent branch, not main: the four R3l.3 files were absent on main despite green CI. First commit restores their exact verified head 6bfcaa586f719fe02d4fad345ca6c01c13e71a4d; second extends the same implementation. This PR targets main directly.

## IMPLEMENTATION
Add updateTaskDetails for the existing DETAILS and PLANNER routes. Existing hierarchy transaction validates priority, description and civil due date, updates all three fields and the common revision/digests in one transaction, records history and independently reads back. No second writer or schema change.

## VERIFY
Four new regression groups test schedule/reschedule/clear, shared projection, invalid and stale requests, no change, rollback and existing project undo. CI pending. Existing admission refusal test now checks HUB details (unsupported), rather than the newly supported PLANNER route.

## WATCH OUT FOR
Synthetic adapter only; actual production buttons remain unchanged. Project lifecycle, Notes import, cross-scope undo policy and native shared write routing remain open. Planner's existing separate create and details calls are not yet a single atomic schedule operation. No production access or activation.

## NEXT
Project lifecycle and assignment transaction coverage; then Notes import and native write routing.

## DECISIONS
Restore missing stacked files before advancing. Reuse existing record validator, transaction and history.
