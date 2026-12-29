# Notes // Orange joint record-history and detached-branch rehearsal

Status: disposable SQLite candidate only. No migration, application runtime,
live JSON writer changes, new writer, automatic synchronization or access grant.

This connects the independently merged N4a history and detached Markdown
branch candidates. The same note identity persists through offline recovery,
review, and an explicit owner edit. A composite stays live or pinned as before.

* Base projection is resolved from the exact captured revision, independently
  checked against the recovered branch. A missing capture is HOLD. Corruption
  is a refusal. The externally verified notebook scope must match before
  resolving a local note ID.
* Revision ordering or existence of a snapshot alone cannot prove ancestry.
  The owner/caller still must supply a verified lineage observation for
  different revisions. The fixture observes actual sequential owner actions;
  this is not a persistent ancestry authority across restored databases.
* Review is read-only. Explicit admission recomputes the complete current
  owner projection and review inside the existing BEGIN IMMEDIATE owner
  transaction. Both branch and current exact state must match the prior
  review. The existing edit mechanics are factored into a transaction-bound
  internal function, preserving revision guards, indexes, and metadata.
* The current source checkpoint, edit and resulting source checkpoint commit
  or roll back together. The detached draft is retained; no retry or deletion
  is automatic. NO_CHANGE or CONFLICT cannot be applied.
* Compositions do not receive copies or change structure during a source edit:
  live slots follow the new revision, pinned slots and historical manifests
  retain the reviewed old revision. Backlinks are unchanged.

The fixture checks exact-byte branch recovery after reopen, stale-review and
same-revision metadata refusal, scope mismatch, missing/corrupt base, source
deletion, same-field conflict, no-change after successful merge, atomic rollback
of owner data + new history records, and both existing and new composite
checkpoints. No history migration, permission policy, document format, persistent
lineage evidence, multi-device routing or presentation is selected here.

Run: `python3 -B tests/hub/test_notes_record_branch_integration_candidate.py`.
