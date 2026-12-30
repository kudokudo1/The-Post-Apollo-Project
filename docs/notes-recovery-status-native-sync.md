# Notes // local owner status in existing Sync Recovery

This extends the [status-only recovery candidate](notes-recovery-status-candidate.md)
to the existing TASKS/NOTES widget's SYNC → RECOVERY tab, without another
writer, sync transport, security service or UI layout takeover.

## User path

1. Open Notes normally, so the existing owner has a reviewed saved source.
2. Open SYNC → RECOVERY. The existing shared Keyring status and its explicit
   ConnectionsBroker presence-only button are unchanged.
3. Under NOTES // OWNER RECOVERY STATUS, click CHECK NOTES STATUS. It uses
   the Notes singleton's existing one-flight JSON owner bridge, not a new
   Process or file reader in the widget. Opening Recovery never loads or
   initializes Notes. While the source is unchecked or the owner busy, the
   button is unavailable.
4. A confirmed result says LAST CHECK VERIFIED, EMPTY, SOURCE CHANGED,
   OWNER BUSY, or review/not-confirmed. The result is point-in-time and
   invalidated on a Notes source change or reload, not a live file watch.
   SOURCE CHANGED requires a normal explicit Notes reload. No automatic
   reload/retry. Backup/lineage explicitly NOT INSPECTED; offsite NOT
   ENROLLED. These are not disabled fake controls or a recovery grant.

## Exact owner boundary

`ApolloHubNotesStore.requestRecoveryStatusCheck()` accepts no path or user
payload. It gates on its own ready/empty state and reviewed saved digest;
the existing `NotesJsonWriterBridge` accepts only `recovery_status`,
exact expected source SHA (or ABSENT), and null source. Request ID, operation,
stdout and child exit are correlated by the existing bridge. The N3g
`json_writer_authority.py` invokes the reused recovery observer through
the existing CLI process and sibling loader using its exact owner module
under Python isolated mode. No second owner is imported or initialized.
The observer uses the existing noninitializing lock and source parser.
It does not admit a backup or SQLite locator from that request. Its result
contains no body, title, note ID, notebook scope, path, digest, raw error,
key or receipt identifier. `NotesRecoveryStatusPolicy.js` requires the
exact allowlisted output and all authority flags false; the mounted
JSON-only route additionally refuses positive backup, lineage or
composition statuses. No malformed or extra fields reach the presentation.

No changes to Tasks writer, Connections broker, Identity Center, existing
attachment recovery actions, actual wallpaper or Notes data format. The
future backup/lineage and offsite adapter requires an explicitly enrolled
Notes-owned backup location and independently reviewed exact receipt, plus
separate Universal Connections/Sign-In mediation and actual NAS/storage
authority. The #5491 candidate can validate those proofs in disposable
fixtures; this mounted JSON-only status request cannot discover or assume
them. No restore, encryption, credential release, remote read/write or
production SQLite cutover is introduced.

## Native qualification

`node tests/hub/test_notes_recovery_status_wiring.cjs` checks strict schema,
rejection of unexpected data/authority and exact existing owner/pane wiring.
`python3 -B tests/hub/test_notes_recovery_status_candidate.py` rechecks actual
disposable JSON, migration, branch and lineage behavior.

`python3 -B tests/hub/test_notes_recovery_status_native_qt.py` mounts the
actual Notes section, actual Notes singleton, actual one-flight bridge,
and real Python -I -B owner CLI in a disposable Qt process fixture. Only
Quickshell's Scope/path/Process primitives are instrumented with Qt QProcess;
the owner source, protocol frames and result are real. It clicks the
actual status button before and after normal Notes load; confirms one
request only, no automatic initialization, actual reviewed source, external
owner save → SOURCE CHANGED, explicit reload clearing the status, recheck,
and byte-identical source across each status observation. Tests both
actual response callback orders and rejects extra path payload. No actual
Fedora Notes or native Quickshell user session was opened.


## Explicit capture-scope preflight

The same Notes Recovery section now also offers **REVIEW CAPTURE SCOPE**.
It is not Capture, Save, Restore, or a PC/NAS picker. The existing one-flight
owner accepts only the already reviewed source digest (or absent-source
sentinel) and a null payload. It acquires the same noninitializing writer
lock and uses the exact bounded JSON + owner marker + asset snapshot
builder shared with the existing general capture rehearsal. Asset and
reference checks are the owner's existing validators. It rereads the
current source under that lock before reporting.

The status and bounded byte length of the checked snapshot are the only new
display values. No source, note identity, path, digest, raw exception, asset
identifier, credential, capture receipt, destination or backup bytes leave
the owner. The snapshot is discarded, not saved or transmitted; all capture,
restore and write grant flags remain false. The review deliberately excludes
SQLite, independently witnessed history/branches, remote transport and NAS.
An empty source, busy or unavailable owner, changed source and unverified
asset inventory are distinguished. The result is point-in-time, cleared on
reload or owner source change, and never retried automatically.

The existing native Recovery fixture now clicks both actual buttons through
the real CLI and checks a synthetic verified asset, damaged asset, stale
source, uninitialized/empty/busy/strict owner and refusal of arbitrary
payload/destination. It compares all synthetic source/asset files before
and after the review. The general capture rehearsal uses the same exact
snapshot helper; its durable fixture receipts and custody boundaries remain
unchanged.

Actual destination eligibility, independent PC/NAS custody/enrollment,
complete history/branch coverage and explicit authorized capture/recovery
remain separate owner decisions. This preflight grants none of them.


## Explicit existing PC-local destination review

After a successful capture-scope review, **CHOOSE PC DESTINATION** uses the
existing external GTK directory chooser implementation (same chooser
mechanics as Hi-Fi, distinct Notes title and namespace). It opens only on
an explicit click; no default path, directory creation, multiple selection
or background scan. Cancel creates no review request. The Notes singleton
reuses the same one-flight Process, then sends the selected exact directory
and the existing reviewed source digest to its own read-only CLI. This is
not a second writer or a grant.

The owner rechecks the bounded source/asset snapshot under its existing
noninitializing lock. It only opens the selected existing directory, refuses
symlink aliases, owner-root ancestors/descendants, insufficient ownership
or privacy, unknown/remote/nonpersistent filesystem types, read-only mount,
insufficient reported free space and changed identity. Linux mount
identity is read from the exact directory FD and mountinfo, not inferred
from a path string. It does not enumerate the directory or probe-write.
On success the local UI displays the exact explicitly selected directory;
its device/inode/mount/type identity remains a transient local review,
not a persistent storage grant, independent custody proof or capture
receipt. The latest review says NOT ENROLLED OR SAVED. Source change,
reload or new selection retires the earlier observation. Apollo NAS
remains explicitly not enrolled; selecting a remote-looking local path
does not bypass Connections/Sign-In.

The native fixture instruments only the external chooser's GUI answer and
runs the actual owner subprocess, using a newly created disposable private
disk-backed destination. It checks exact picker command, cancel, owner
review, replacement identity, privacy rejection, symlink/source-root
refusal, stale scope and tmpfs rejection; no destination/source bytes
change. For a cloud fixture whose checkout is tmpfs, set
PA_NOTES_DESTINATION_TEST_ROOT to an authorized disposable disk-backed
scratch directory; real production review never uses this test variable.
The chooser's GTK mechanics are also verified with a synthetic GUI
primitive, not a live desktop interaction.

Canonical Notes writer and existing disposable capture receipts are
unchanged. This selection does not enable actual capture: durable
notebook identity, destination custody and retention policy must still be
explicitly admitted before general production capture and recovery;
independent NAS enrollment and complete history coverage remain separate.


## Proposed PC destination enrollment and retention (developer rehearsal)

After an exact PC directory review, **REVIEW ENROLLMENT PLAN** opens a local
presentation of the proposed policy. It does not start a process or offer an
enrollment/write action. The operator must separately decide whether to
admit this policy: one immutable local notebook identity, one PC destination,
one private custody marker in that folder and one exact owner-held receipt,
retain all committed generations with no automatic deletion or overwrite.
No actual user folder is enrolled by review or by opening the plan.

The developer-only enrollment candidate reuses the existing disposable
general capture owner and its fixed PC artifact role, reviewed source +
asset snapshot, explicit immutable notebook identity and atomic primitive.
It does not add a CLI or production destination writer. Prepare returns an
exact plan bound to that notebook, reviewed source/asset snapshot and
selected directory FD identity. The caller independently retains the plan
and expected receipt digests. Explicit confirmation is required; the private
marker is exclusively created via the pinned directory FD, fsynced and
read back, then the owner-held exact receipt commits last. No capture bytes
are in the marker. It contains random custody identifiers, a plan digest
and retention policy, not note content, path or credentials. Existing marker
or receipt refuses, and a partial marker is held without re-adoption,
cleanup or overwrite. Replacement, changed source, changed identity, and
unavailable or unsafe targets refuse. The existing read-only destination
FD review also confirms the currently visible path's mount identity.

Restart inspection independently verifies the retained owner receipt and
exact marker, requiring the same device/inode/type; historical mount IDs
are not treated as durable identity. A genuine device reassignment stays
on HOLD, not automatic re-enrollment. Existing source edits and capture
generation receipts remain separate. The candidate verifies two actual
synthetic retained generations via the existing capture owner, with first
generation and custody files unchanged and duplicate generation refused.
The enrollment inspection grants no capture, restore or delete authority.

The fixture deliberately only admits the existing fixed disposable PC
role; arbitrary production selections remain review-only. This does not
prove protected destination custody or authentication against a same-user
malicious process. Actual local notebook/destination enrollment, stable
device reassignment/recovery policy, secure long-term receipt trust and
retention, full history scope, separate NAS enrollment and capture/restore
authorization remain operator decisions. No production mutation is
introduced.
