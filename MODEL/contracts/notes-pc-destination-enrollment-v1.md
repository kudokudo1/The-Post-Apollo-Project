# Notes PC-local destination custody — append-only v1

Operator policy: one PC-local destination per canonical JSON Notes notebook.
Build history; no automatic deletion, rollback, retention cap or purge.
NAS and hybrid transport are outside this enrollment transaction.

In Notes/Tasks Sync > Recovery, review current capture scope, choose an existing
private local PC directory, open the enrollment plan, prepare the exact
owner-reviewed plan, then separately confirm PC enrollment. Preparation makes
no writes; confirmation is for the displayed folder, source/snapshot digest and
plan/expected receipt digest. It creates custody metadata only, not a backup.

The existing JSON Notes owner is the one authority and lock. The durable
original attempt in its existing data directory is recorded before any external
mutation. It names one immutable notebook and destination ID, exact source and
snapshot digest, directory dev/inode/mount/filesystem, and append-only policy.
The destination marker is created exclusively relative to the pinned directory
FD and fsynced. No note paths or bodies are in that marker. The owner receipt
commits last after exact recheck and is itself read back. Both owner records
are private and retained; ordinary note edits neither replace them nor revoke
the enrolled association.

Check PC Custody explicitly invokes the same owner in a fresh process. Exact
retained attempt, receipt, marker and directory dev/inode/filesystem must agree.
Missing/inconsistent/replaced/unsafe records or an interrupted attempt are
HOLD; no automatic adoption, cleanup, retry, move or reset. Historical mount ID
is not assumed stable across restart. The current process's mount is still
verified local and writable. No credentials, remote services, second writer,
raw SQLite access or automatic source modification. Same-user hostile writes
are outside the existing advisory-lock trust boundary.

Enrollment provides an immutable, verified link only; canCapture, canRestore,
canDelete remain false. A future explicitly confirmed generation writer must
use the same owner and enrolled destination, append independent immutable
generation records, verify readback, and preserve all prior generations. No
automatic backup scheduler or retention deletion is included in this patch.

Tests use synthetic disposable notebooks and actual disk-backed selected
directories, including native Qt pointer > singleton > QProcess > owner CLI,
stale source/path, interrupted prior-to-marker and post-marker attempts,
exact restart and changed marker/directory HOLD. No actual user enrollment or
capture was performed.
