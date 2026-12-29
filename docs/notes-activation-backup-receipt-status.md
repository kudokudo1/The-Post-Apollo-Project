# Notes // exact existing activation backup receipt, status-only rehearsal

**Status:** fixture-only read-only evidence adapter; no mounted status route,
new backup location, chooser, capture, archive, migration, restore, key
access, offsite transfer or new authority. Notes continues to own its local
data. The shared Sync Recovery source check stays JSON-only.

## Audit: which backup already has an actual owner?

- [N3e migration rehearsal](notes-record-migration-n3e.md) takes source
  bytes and an explicitly supplied empty private **disposable** directory.
  No approved production backup directory, target picker, receipt
  inventory, live migration or backup transport is installed.
- [N3g JSON authority](notes-writer-authority-n3g.md) has one actual JSON
  owner. Its attachment strict-policy preparation path creates a specific
  reviewed activation snapshot in the fixed
  `apollo-hub-notes-attachment-preactivation-v1.json` slot, with exact
  `{sourceHash, backupHash, backupBytes}` receipt. The owner may explicitly
  archive that same reviewed file under the fixed
  `apollo-hub-notes-attachment-preactivation-v1.json.<backupHash>.retained`
  owner-relative name, only in the existing offline archive primitive.
  See `prepare_attachment_backup_candidate`,
  `archive_activation_backup_candidate`, and
  `activate_from_backup_candidate` in `scripts/notes/json_writer_authority.py`.
  The mounted attachment activation panel can retain a transient explicit
  backup receipt within its review flow. This is **not** a selected
  general-purpose Notes backup target, persistent reviewed receipt registry,
  or historical/offsite recovery authority.
- [Shared Sync Recovery](notes-recovery-status-native-sync.md) is mounted
  through the actual single-owner Notes bridge. It intentionally accepts
  only the current reviewed JSON source hash and null payload, and its
  strict presentation schema refuses positive backup/lineage status.
  Its existing Universal Connections keyring presence check is not
  permission or key unlock.

## Explicit receipt observation, no path

`observe_activation_backup_receipt(root, reviewed_source_sha256, receipt, slot)`
requires a caller-supplied reviewed local source SHA or ABSENT, the exact
existing owner receipt, and **active** or **retained** selection only.
The owner directory is an explicit disposable fixture argument, not a live
path discovery mechanism. A retained name is constructed only from the
reviewed SHA. No fallback from active to retained, directory scan, arbitrary
filename, remote lookup or location setter.

The existing noninitializing owner lock confirms current source, parses its
existing canonical format, then reads exactly the fixed private artifact
without modifying it. The supplied receipt must match exact bytes and
length; the artifact's original source hash, legacy marker, bounded
content-addressed asset bytes and reserved references are checked using
the existing owner parser, storage and media validators. A canonical
snapshot readback must match the existing encoding. This is local receipt
consistency, not authenticity or independent custody.

If the original source hash matches the reviewed current source, reuse the
owner's existing read-only activation snapshot generator against current
source and asset inventory, retaining the original legacy snapshot marker
even if today's actual owner marker is strict. The status describes
source/asset equality, **not** marker equality or authorization to revert
the current strict policy. If the stored source hash differs from the
reviewed current source, the verified receipt is historical only; current
asset inventory is not inspected as part of that historical comparison.

| Status | Meaning |
| --- | --- |
| LOCAL_ACTIVATION_BACKUP_RECEIPT_REQUIRED | exact selection/receipt missing or malformed; no owner I/O |
| LOCAL_ACTIVATION_BACKUP_UNAVAILABLE | selected fixed slot not present; no fallback |
| LOCAL_ACTIVATION_BACKUP_UNVERIFIED | byte/digest/shape/source/asset/permission validation failed |
| LOCAL_ACTIVATION_BACKUP_SOURCE_ASSETS_MATCH | original reviewed source + actual current asset inventory exactly match the activation snapshot |
| LOCAL_ACTIVATION_BACKUP_ASSETS_CHANGED | reviewed source unchanged, asset inventory differs |
| LOCAL_ACTIVATION_BACKUP_INVENTORY_REVIEW | receipt itself matches, current inventory cannot be safely compared |
| LOCAL_ACTIVATION_BACKUP_HISTORICAL | exact old receipt, not the current reviewed source |

Status is in the existing #5491 sanitized shape: no source text, asset bytes,
IDs, hashes, path, receipt details, raw error text or size counts leave the
observer. All authority/credential/restore/capture/write/offsite flags are
false. Candidate/lineage remain NOT_INSPECTED. The currently mounted JSON-only
policy **rejects** every positive backup-observation state from this fixture,
rather than silently opening a new production route.

## Decisions still needed before an actual general backup review UI

1. A Notes-owned, explicitly chosen local backup destination/reference
   contract, including what is a general complete backup versus an historical
   attachment activation snapshot or document branch/checkpoint. Existing
   Shelf/storage selection may provide the choosing surface once its exact
   owner contract is approved; no raw paths through the existing status
   request.
2. Who retains the independently reviewed exact receipt across restarts and
   which stable notebook/installation identity binds it; the existing
   activation receipt does not supply a durable protected receipt registry
   or prove a computer/device identity. Do not treat a copied hash, file
   location or matching bytes as authority.
3. The local retention/export and authorized read-only reopen policy for
   all components (note bytes, attachment assets, pinned revisions,
   branches and composites). A JSON-only local receipt is insufficient
   to assert general backup coverage.
4. For future Apollo NAS, reuse [the existing independent custody strategy](connections/timew-c5-local-to-protected-genesis-quarantine.md):
   separate hardware and fresh approved source/identity/role/key enrollment
   mediated by Universal Connections/Sign-In, exact committed ciphertext
   receipt/readback, owner-approved recovery destination, permission and
   revocation. No live remote access, key selection or security algorithm
   is defined by this local fixture.

## Verification

Run `python3 -B tests/hub/test_notes_activation_backup_status_candidate.py`.
Actual disposable existing Notes owner prepares and, when applicable, archives
or activates a synthetic activation receipt; the observer then only reads.
Tests compare every fixture file's bytes before/after, verify both exact
fixed slots and no fallback; strict policy marker after activation; same
source changed assets; historical vs stale current; altered receipt,
malformed/counterfeit artifact, symlink and busy owner; empty/no owner;
current inventory damage. Actual mounted status policy refuses the fixture
backup status and the CLI has no route to this observer. Existing activation,
status-only recovery and mounted wiring tests run unchanged.
