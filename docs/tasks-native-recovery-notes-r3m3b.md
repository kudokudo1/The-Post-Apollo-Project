# TASKS R3m.3b // Native Notes and global recovery
Baseline 52211418123b13cac07a3f72d61961160f5c0ccb; #3905/#3907 merged (11/11 each), #3909 13/13 PASS at preflight, awaiting merge.

## IMPLEMENTATION
One existing CI-only Quickshell writer now supports read-only recovery previews and confirmed global undo/redo. The host retains a session-local exact review token, consumes it on any write attempt, and refuses mismatched confirmation. Preview leaves the revision unchanged and does not publish a folder write acknowledgment. Native review binds the exact revision/digest/target; stale or busy confirmation refuses. Actual Notes editor receives a synthetic saved note detail and invokes its existing CREATE TASKS handler through that same process; no secondary Notes writer is created.

## VERIFY
New native smoke imports two identical checklist labels with distinct occurrences and completion states, reviews and confirms undo/redo, then invalidates a review with a competing write. Independent database readback verifies the resulting IDs, fields, provenance and revision. Existing native mixed write and review suites remain unchanged. CI pending.

## WATCH OUT FOR
Saved-note detail is an injected synthetic source, not a real Notes database; user-click simulation, dynamic folder binding, full uncertain-write recovery and production handoff are still outstanding. Fixed p1 fixture projection remains; no production activation, data access or workstation changes.

## NEXT
Dynamic native project binding and explicit uncertain-write reconciliation, then production handoff and migration rehearsal review.
