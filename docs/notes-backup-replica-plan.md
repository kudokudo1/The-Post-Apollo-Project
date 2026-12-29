# Notes // independent backup replica plan (Orange)

**Fixture only; no production backup route or real NAS connection.**
The operator's selected destinations are PC-local, Apollo NAS, or both.
Notes remains the local canonical document owner; backup targets are never
another primary, alternate live writer, sync authority, or master election.
A disconnected NAS cannot block Notes editing.

The existing N3g attachment preactivation snapshot and reviewed receipt
provide exact JSON source and captured content-addressed asset inventory.
The plan builder reads that exact owner-produced snapshot under its existing
noninitializing lock and requires agreement with the current source and
asset set. It checks both again after any independent lineage inspection.
No capture, archival, activation or restore operation is offered.

An optional, separately reviewed **disposable candidate** can contribute
its settled private SQLite file, exact independently witnessed lineage tip,
branch envelope, and exact composition checkpoint. The existing
query-only persistent lineage/composition verifier checks these before
recording immutable byte identities; it does not equate that candidate
with the current JSON owner. The plan is not an atomic complete Notes
notebook capture or proof of all branches/history. It never claims full
coverage. JSON activation and candidate evidence remain separate scopes.

The immutable plan includes version, selected destinations, exact source
hash, asset inventory digest, optional notebook/note/revision/witness,
branch and checkpoint identity, and artifact name/hash/length list.
The plan digest binds the exact selected scopes and destinations. It
must be retained by the Notes owner, outside replica storage; it is
not a signature, enrollment, durable receipt registry, or authority.

PC-local verification independently reopens only the fixed expected
artifacts in an explicitly supplied **private disposable** directory,
using existing private artifact readers and exact byte readback. Missing,
extra, symlinked, unsafe or changed files require review; no repair,
overwrite, retry, restore, or fallback. NAS is only a simulated byte
readback using the same expected identities; no endpoint, mount, secret,
real account, encryption, network access, remote upload or NAS authority.
Its outcomes are deliberately named NAS_FIXTURE_*. A future permitted
adapter must independently verify the actual destination's committed
receipt/readback, not simply echo a PC receipt.

Each destination yields a plan-bound independent status. One may pass
while the other fails or is unavailable. Unselected destinations remain
distinct; repeated or cross-plan observations are refused. The sanitized
status contains no hashes, paths, document text or identifiers; all
authority flags remain false, including real offsite verification.
The existing mounted JSON-only recovery request is unchanged.

Still needed: general Notes-owned backup capture scope and identity,
durable reviewed receipt storage and retention, explicit approved PC target
selection, backup of all desired history/branches/composites, separately
enrolled Apollo NAS route and protected receipt/readback via existing
Universal Connections and Sign-In, recovery destination selection and
separate explicit authorization. Do not make Notes online-dependent.
No live writes, production SQLite activation, new security subsystem,
or backup transport is introduced.

Run `python3 -B tests/hub/test_notes_backup_replica_plan_candidate.py`.
Tests use actual synthetic N3g owner artifacts and a separate witnessed
SQLite candidate with a detached branch and live/pinned composition.
They independently reopen disposable local replica files, simulate NAS
readback, reject stale/tampered artifacts and cross-plan status, and
verify no changes except explicitly staged test fixture mutations.
