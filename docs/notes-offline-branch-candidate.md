# Notes // Detached offline branch candidate

**Status:** isolated rehearsal. No mounted widget, new writer, migration, protected access, sync, or production activation.

## Model

The existing Notes owner retains the authoritative document. Its current record storage candidate already separates body and metadata and rejects stale revision writes; the live JSON writer already verifies the exact source bytes and writes under one private lock. This candidate adds no database, storage path, filesystem access, CLI, provider, or replacement owner.

- An owner-provided projection carries a stable notebook scope, the existing notebook-local note ID, exact revision, owner record digest, title and Markdown body. Notebook scope is an opaque input for this rehearsal, not a newly selected storage identity. Equal `n1` identifiers from different notebooks never identify the same document.
- A cache alone is not a branch. The first actual offline title/body edit produces a detached branch with an exact base and a local sequence. Later edits require its current branch hash. Reverting to the base does not lose the branch's identity. Reconciliation does not allocate a new note ID.
- Three-way comparison is conservative and only applies to the title/body of a Markdown note. Each field can be selected if one side is unchanged or both sides agree. Different simultaneous modifications of the same field are conflicts. A conflict produces no proposed content and retains the immutable base, local draft and current source. Structured spreadsheets, presentations, diagrams, attachment semantics and fine-grained merges require their own contracts.
- Current source absence, different notebook/document identity, unverified historical base, regressed revision, same-revision changed content, or unverified ancestry enters HOLD. A different revision needs an explicit owner observation bound to both exact projection hashes; merely having a numeric revision or the old checkpoint does not prove ancestry. These inputs are not credentials or an authorization mechanism.
- A REVIEW result includes the exact current projection and proposed title/body. A later change to the current source or local branch invalidates that review. The eventual owner must verify ancestry/permission and carry exact expected current state into its atomic revision-guarded commit; the candidate cannot apply, automatically retry, transfer authority, or resolve conflicts on its own. NO_CHANGE is not a write.
- An explicit fork is a proposal for a distinct target identity, with the original projection and exact branch digest retained as provenance and initial revision 1. Only the owner may allocate and admit an unused identity. The existing owner retains folder, tags, favorites, links and other record semantics rather than accepting a snapshot of unrelated metadata from this prototype.

## Recovery boundary

`pack_branch` returns canonical, bounded bytes and their SHA-256; `unpack_branch` takes exact bytes plus an independently retained reviewed digest, verifies size, encoding, fields, identity, revision, Unicode and canonical bytes, and reconstructs the immutable branch. A malformed, changed or unsupported envelope refuses rather than repairs. This recovers only the detached branch state and base projection, not a whole notebook or every edit in its lifetime. Hashes do not prove authenticity or provide encryption.

The existing N3e source-byte backup and recovery-copy rehearsal and N3g writer-ownership fence remain separate and unchanged: [migration rehearsal](notes-record-migration-n3e.md), [writer authority](notes-writer-authority-n3g.md). The future persistence owner must decide how branch envelopes are kept privately, atomically and recoverably, what verified lineage source resolves them after restart, how access/retention is applied, and how forks, attachments and full record history are handled. A stale restore must not overwrite a live original.

Like the Hospital continuity model, durable object identity is distinct from a temporary work session or handoff. Hospital's records are not a general document merge engine; no dependency on Hospital or Time Machine is created.

## Verification

```sh
python3 -B tests/hub/test_notes_offline_branch_candidate.py
```

Fourteen tests cover first-edit branch creation, stale branch hash, scoped identities, missing/bad ancestry, equal/reverted drafts, exact fast-forward review, disjoint field reconciliation, same-field conflicts with both sides retained, exact reviewed backup recovery and tamper refusal, deliberate forks, Unicode and bounds, and a real in-memory transaction with the existing Notes SQLite candidate. The latter reads the actual owner note detail, introduces a remote title change and a separate metadata update, rejects stale revision admission, explicitly re-reviews, applies only through the existing `edit_note`, and verifies folder/tags/favorite/relationships, the neighboring note, and SQLite integrity. No operator file or native widget was accessed.
