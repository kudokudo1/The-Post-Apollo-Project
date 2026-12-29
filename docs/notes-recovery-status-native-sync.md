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
