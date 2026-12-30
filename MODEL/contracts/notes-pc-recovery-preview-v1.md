# Notes selected PC history recovery preview — read-only v1

Requires verified PC-local enrollment and an explicitly verified history
generation. From existing Sync > Recovery: CHECK PC CUSTODY, CHECK PC HISTORY,
select previous/next generation, then PREVIEW SELECTED RECOVERY. A point-in-time
comparison is shown for that exact selected generation, not a restore plan that
can execute. Changing generation, source, custody or starting another capture
clears the displayed preview.

The existing canonical JSON owner rechecks the current reviewed source and
bounded JSON + asset snapshot, the enrolled directory/marker and owner receipt,
the paired generation chain and exact selected receipt. It reads actual selected
artifact bytes using the history reader pinned to the admitted directory FD,
verifies size/hash/identity, decodes the existing snapshot format, validates
the source via canonical Notes policy and every content-addressed asset with
the existing media/reference validators. It repeats the independent exact
current/selected artifact and owner receipt checks before publishing evidence.

The view reports current / backup / current-only / backup-only / changed / same
counts for canonical note and folder IDs and actual asset inventory. Record
changes include text, revisions, metadata and relationships; relative order
and ID allocation differences are separately indicated. Exact byte equality
of JSON source, inventory, owner policy and full snapshot is distinguished
from normalized semantic counts. Schema versions, total asset bytes and
distinct referenced assets are shown. No note title/body, asset file name,
raw asset bytes, or source document leaves the canonical owner boundary.
The source and destination remain untouched.

Wrong or stale scope, mismatched receipt, interrupted chain, corrupt current
asset or selected archive, substituted folder, changed owner marker or other
uncertainty returns HOLD, no comparison. No automatic recovery or retry;
no restore/write/delete permission or action, no NAS, credentials or other
service's database. This is not a complete recovery of all widget data or
anti-rollback proof.

Tests: disposable real files and exact owner CLI, including prior/current
generation comparison, note/folder/asset differences, stale/malformed custody
and corruption refusal, native pointer navigation and displayed comparison
labels, no byte changes during review. No actual user recovery was performed.
