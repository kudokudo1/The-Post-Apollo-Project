# TASKS R3m.1 // Native shared writing
Baseline 7f4a82bab8eee609c62192664726b99722aa649e. R3l.8 #3899 9/9 PASS but unmerged at preflight; independent main-targeted native rehearsal uses merged R3l.3–7 operations.

## IMPLEMENTATION
One persistent Quickshell.Io process dispatches existing shared admission transactions. Session/sequence, bounded messages, one in-flight request, matching revision/digest and independent readback before UI-ready publication. Real Hub, PROJECTS, Planner schedule, TODAY and Planner components mount one injected synthetic snapshot. Existing PROJECTS assignment and Planner saveDate handlers submit through the process; Hub toggle handler exercises a refused derived completion. Creation calls fixture facade directly. Errors or ambiguous completion lock all consumers, retain draft state; no automatic retries.

## VERIFY
Native CI pending. Independent final SQLite read verifies three accepted writes, refused group completion, original task and origin preservation and no legacy JSON creation in isolated XDG data.

## WATCH OUT FOR
Only initial native routes are connected. No native Notes, folder editor integration, recovery confirmation, user-click simulation, or production activation. This does not prove all native save handlers or full-size/uncertain-commit recovery. The writer fixture deliberately locks on any failure; later recovery needs explicit readback and re-admission.

## NEXT
Complete native success paths for Hub/folder/Notes/Recovery and contention/refusal, then qualify production authority and migration.

## DECISIONS
Reuse existing shared transaction and policy implementations. Keep one explicit synthetic process, no production file modifications.
