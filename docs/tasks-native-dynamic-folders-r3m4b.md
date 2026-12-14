# TASKS R3m.4b // Dynamic native project folder binding
Baseline c167d71acb19d87bf4862c0ffa676736793a3580; #3912 merged with 14/14 checks.

## IMPLEMENTATION
One shared CI-only process publishes validated project-scoped folder receipts, all at the same authority revision/digest. Each injected facade binds a fixed project ID; edits carry it explicitly. PROJECTS selection drives its actual embedded folder editor in the native rehearsal. Deleted or absent projects lock instead of redirecting edits. Separate unsolicited snapshot broadcasts from command acknowledgments; the editor's existing standalone and legacy fixture modes remain available.

## VERIFY
Native smoke exercises creation, switching before deferred dispatch, destination folder edits, lossless subtree transfer, deletion with destination, removed-project refusal and final independent database readback. Existing mixed native writer, recovery and legacy folder suites rerun. CI pending.

## WATCH OUT FOR
The test projection sends all local project receipts in one bounded frame; production pagination/large data behavior is not qualified. The only shared UI change is in its explicitly injected fixture host handling. Production leaves this host null. Project switch draft UX and uncertain-write native review/re-admission remain open; no production activation, data or workstation changes.

## NEXT
Native interrupted-write inspection/re-admission with explicit review, then production handoff and migration qualification.
