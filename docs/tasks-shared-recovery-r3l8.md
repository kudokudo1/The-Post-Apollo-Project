# TASKS R3l.8 // Shared Notes admission and explicit global recovery
Baseline deb5040ce3876ba789c8ff6ce14b0ea686cc96fb; #3896 and #3897 merged, 7/7 and 9/9 exact-head workflows passed.

## IMPLEMENTATION
The common fixture admission adapter now dispatches Notes batch import and explicitly separate RECOVERY undo/redo. Global recovery reads the existing history, requires a review with exact current revision/digest and target digest plus confirmation, then restores the entire validated local model inside one transaction. Counters never rewind. Ordinary PROJECTS recovery remains unchanged and cannot cross its scope. Notes import reuses the already verified transaction and accepts the common synthetic fixture guard.

## VERIFY
Four regression groups cover Notes admission, duplicate refusal, global undo/redo, project deletion/transfer recovery, scope guards, stale/confirmation/target refusal, fault rollback, and redo invalidation. CI pending.

## WATCH OUT FOR
Global undo intentionally covers the latest local history entry, not an arbitrary operation or per-interface selective undo. The preview is a minimal count/identity contract, not a finished UI or semantic diff; no native confirmation UI or production authorization. Remote/custom data refuses. Global recovery rewrites only the disposable database in one SQLite transaction and does not remove the database file. No live data or workstation changes.

## NEXT
One native shared write transport and receipt path. Connect actual consumers with explicit capability/fixture admission; verify mixed writes and stale/failed confirmation. Define presentation of recovery review and hierarchy commands before production activation.

## DECISIONS
Separate explicit global recovery from project-local undo; preserve all existing identities and counters. Reuse the existing journal rather than introducing a new history store. Main-targeted PR only.
