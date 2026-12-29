# Notes // Orange witnessed lineage rehearsal

**Status:** opt-in disposable SQLite candidate. No production migration,
runtime API, new filesystem owner, permission grant, or automatic synchronization.

The prior history/branch integration accepted an owner-generated ancestry
observation. This candidate demonstrates one way to derive that observation
from durable, integrity-checked owner transitions rather than a numerical
revision comparison or the existence of two unrelated snapshots.

- An explicit enrollment captures the current note as the first lineage
  edge. It proves nothing about earlier revisions. The same existing note
  identity is retained.
- The caller supplies notebook scope and an independently retained latest
  reviewed tip. Each edge binds notebook, note ID, revision, previous edge
  hash and the complete captured owner record digest. The bound is 256
  revisions per enrolled note for this rehearsal. No historical rewrite,
  automatic pruning, fallback or re-enrollment after a gap is allowed.
- A witnessed edit executes the existing owner edit mechanism, captures the
  resulting snapshot, and appends its transition in one transaction. The
  branch merge uses the same mechanism. Failed capture or edge insertion
  rolls back owner data and history. No alternate live write path is added.
- A fresh verifier reads the edge chain and checks every referenced immutable
  history snapshot, exact reviewed latest tip, notebook identity, historical
  base, and current authoritative record. A known older database restore,
  same-revision tamper, unwitnessed revision change, source loss, missing base,
  chain corruption or capacity overflow cannot establish ancestry. Only
  explicit, still-current review can advance the note; conflict and no-change
  cannot apply.
- The fixture independently stores the recovered branch bytes and reviewed
  digest/tip, closes the database, and launches a fresh process to verify the
  merge plan using a SQLite read-only connection. The same note and pinned/live
  composite references remain intact after the explicit owner merge.

This is a **custody-independent contract**, not a trust root. A hash chain
does not authenticate a notebook, a source database, or a caller. The
independently retained latest tip must itself be trusted and rollback-resistant.
This rehearsal deliberately does not choose the production custody/admission
mechanism or guarantee safe persistent publication of the tip and owner
transaction across process failure. A committed owner edit with a lost receipt
fails closed until an authorized recovery path exists. Replaying both an old
database and old receipt together cannot be detected without a trustworthy
external latest-tip authority.

Only witnessed title/body edits and branch merges are enrolled. Metadata,
move/link/delete, import/restore, migration, attachment and cross-device writes
through existing owners are not automatically witnessed; any resulting gap is
refused, even if numeric revisions and history captures exist. No schema
version change or production storage migration is involved. Other document
types, long-chain compaction, and efficient incremental verification require
further decisions. The current bounded verification reads full historical
snapshots and is not a production navigation or per-keystroke algorithm.

Run: `python3 -B tests/hub/test_notes_record_lineage_candidate.py`.
