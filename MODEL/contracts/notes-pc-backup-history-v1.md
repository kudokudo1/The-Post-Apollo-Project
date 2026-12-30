# Notes append-only PC history v1

Requires the verified PC-local enrollment in the existing canonical JSON Notes
owner. In Sync > Recovery, CHECK PC CUSTODY, CHECK PC HISTORY, PREPARE BACKUP
GENERATION, then separately CONFIRM BACKUP CAPTURE. Preparation reads the
canonical bounded current source and asset snapshot, checks the enrolled
destination and available space, and displays exact generation, byte count and
folder. Nothing is saved until confirmation. Previous/next inspect an exact
generation independently; metadata chains and selected artifact are verified,
not a claim that every artifact was simultaneously reread.

Capture freezes the reviewed exact source, snapshot digest/size, local
directory identity, enrollment receipt, sequence and prior generation receipt.
The same Notes writer lock covers confirmation and capture. Owner history
keeps immutable original attempts and receipts in a private directory; a new
attempt must extend the complete exact paired receipt chain. Original attempt
is persisted before creating an exclusive generation directory and private
snapshot.json beneath the pinned enrolled FD, on its same verified local
mount. The snapshot uses the existing bounded canonical JSON + asset snapshot
builder, not a new data owner. Files and directories are fsynced; independent
readback checks digest, size, identities and the exact source/custody again
before the owner commits the matching receipt last. Exact confirmed expected
receipt must match the result.

Missing/corrupt/mismatched receipt, unknown original operation, substituted
directory, damaged selected artifact or stale reviewed source fails closed.
A completed receipt after a lost response can be explicitly verified; no retry,
adoption, cleanup, overwrite or deletion. An unresolved original attempt holds
further history operations, without deleting prior generations. On each new
capture the chain and latest artifact are independently rechecked; previous
and next inspect other selected artifacts on request. An enrolled notebook may
continue to edit ordinary Notes; snapshots are historical. Same-user hostile
external manipulation remains outside the existing advisory lock boundary.

No restore, purge, cap, rollback, encryption change, NAS, network transfer,
automatic backup or second writer. The snapshot is private local JSON+assets;
not a complete backup of SQLite or any other service. It does not imply
production enrollment or actual backup of user data in this development test.

Verification uses disposable actual filesystem and native Qt pointer through
the canonical owner CLI, two generations with unchanged first bytes, explicit
no-write review, stale source and substituted destination, injected free-space
failure, crash before/after artifact, exact receipt after response loss and
independent selected-artifact corruption checks.
