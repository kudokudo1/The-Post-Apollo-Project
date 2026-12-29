# NOTES // N3 history and composite references — isolated candidate

**STATE //** Rehearsal only. Existing record candidate connection; no path, runtime mount, production migration, permission grant, UI or new writer. Base schema remains 2 and the production guarded JSON path is untouched.

## Existing owner

N3 already establishes stable note identity, guarded revision updates, ordered links, backlinks, and one caller-owned record connection. See [N3 record storage](notes-record-storage-n3a.md) and its [editor adapter](notes-record-editor-n3f.md).

The new `scripts/notes/record_history_candidate.py` is a disposable extension of that same owner candidate. It is not imported by the live writer or bridge. Explicit initialization adds only namespaced experimental tables after the existing owner has initialized the candidate. There is no filesystem discovery or new persistence service.

## Immutable captured revisions

- A note checkpoint binds its exact existing `n#` identity plus expected revision. It captures the complete confirmed note detail (title, body, timestamps, folder ID, tags, favorite, links) through the existing candidate's transaction-local detail reader. The capture refuses a changed revision and is idempotent for the same exact payload.
- Payloads store canonical metadata separately from bodies. Body bytes are content-addressed with SHA-256 over UTF-8, so unchanged bodies across metadata revisions are not duplicated. The complete note detail carries the existing canonical digest.
- History catalog pagination reads only metadata. Explicit historical detail checks both hashes. Captured identities survive original note deletion without ID reuse or implicit restoration. The history extension does not change existing unlink/delete semantics.
- Captures are **explicit**, not automatic on every save: uncaptured previous revisions cannot be reconstructed. History reflects note-local metadata, not historical folder labels, target titles, external media bytes or attachment retention. Those are later ownership decisions.

## Composite reference rehearsal

Compositions have an independent monotonic candidate `c#` identity and revision. Each composition contains an ordered set of local reference slots (`r#` identity scoped to the composition) referencing existing note IDs. A slot may be live or pinned to an explicitly captured note revision. A note can appear in multiple slots, without additional note copies. Reference replacement is atomic and guarded by the exact composition revision. This does **not** select a viewport, canvas layout, document format or production storage schema.

Live references resolve current note metadata; pinned references resolve the saved version. Missing sources remain visible as missing. New live references cannot target nonexistent notes. Backlink pages are derived from the same references, not a duplicate mutable relationship record. Existing note-to-note links retain their original owner.

A composite checkpoint takes the reviewed composition revision *and* exact expected source revision for every slot. In one SQLite transaction it verifies those versions, captures current source versions if needed, and stores the composition's ordered references with exact revision/digest. Multiple checkpoints may share a composition revision if live source revisions changed; identical checkpoints reuse the same identity. A changed or missing source refuses the entire operation. Historical verification does not depend on the current note or composition content.

No placement coordinates or format-specific merge behavior are chosen here. Offline working branches and reconciliation remain separate work; do not confuse a captured version with a mutable offline branch. Checkpoints contain note-local content and references, not guaranteed backup copies of external assets. Snapshot custody, retention, revocation and protected access need operator/owner review. Append-only triggers and digest verification defend against accidental inconsistency, not an untrusted process controlling SQLite.

## VERIFY

`python3 tests/hub/test_notes_record_history_candidate.py`

Uses actual detached JavaScript legacy fixtures and the real SQLite record candidate. Exercises exact identity/body/metadata recovery; content dedup; metadata-only projections under SQL authorizer; stable slots, live/pinned references and backlinks; stale/missing source refusals; atomic rollback on injected failure; checkpoint idempotence and multiple source versions; original deletion, new stable identity, fresh connection, immutable guard and hash-corruption detection.

Candidate is **not activated** in Notes, not a production migration, not approval of layout, sync protocol or a new grant. Retain prior owner, bridge and cutover requirements. Native user-facing Notes verification remains separate.
