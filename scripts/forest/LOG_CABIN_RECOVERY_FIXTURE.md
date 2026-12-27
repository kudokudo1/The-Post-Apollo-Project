# Forest Mind // Log Cabin recovery rehearsal

Development / public synthetic fixture only. No protected Forest access,
production storage, live data migration, deletion, learning approval, or
runtime dispatch. The test host chooses the three disposable stores; none is
derived from HOME, an account label, a widget or a storage-device scan.

## Existing ownership, not another store

| Layer | Existing contract and boundary |
|---|---|
| Original conversation and attempts | B1 injected SQLite original sessions/turns, B3 unique durable attempts, B4d read-only lineage and B4f transaction-coupled terminal outbox. Runtime retains original effects and lifecycle. A copied terminal event is not an authenticated settlement. |
| Mind | M2/M4 revision-pinned current history; M7a–f bounded derived reference selection, cache, independent version/domain generations and composition. M7j original Leaf refinement/lifecycle is design-only (see `MIND_ORIGINAL_RECOVERY_M7.md`); no approved durable Leaf writer is supplied here. |
| Leaf | Distinct approved semantic identity and immutable revision/provenance. The original Forest `learning/foundation.py` (blob fb79b392, original frozen commit 28895aaf) preserves revision lineage and separate domain generations using append and local lock. Those are historical design evidence, not modern storage authority. Conversation turns, model outputs, derived summaries and task-local Hot/Warm fragments do not become Leaves merely by being retained. |
| Log Cabin | An isolated recovery store chosen by its owner; it need not be a NAS. Local/offline removable media can be a candidate, subject to actual filesystem reliability, independent custody and permission. Three separate test files here exercise isolation of the original, sealed copy and reopened rehearsal. Same-disk siblings do not establish independent physical failure domains or trusted off-host recovery. |
| Shelf / Notes | Shelf's existing file manager owns explicitly selected regular-file/directory operations; Notes' exact field acquisition is owned by saved-note writer (`MODEL/contracts/ai-notes-owner-projection-v0.md`). Neither authorizes a Forest source, nor turns arbitrary files into approved knowledge. |
| Trash / Archive | Trash++ V2z uses actual SQLite online backup with exact known schema, independently precreated private workspace, digest and separate recovery copy (`scripts/trash/ARCHIVE-BACKUP-MIGRATION-SAFETY-V2Z.md`). Reuse that non-destructive pattern, not its Archive-specific schema or protected capture rights. Ordinary recoverable file Trash is distinct from Forest semantic Leaf retirement/destruction and from Archive source authorization. |

C5 remains deny-only for protected Forest list, title, read, generate, writer
and output authority
(`docs/connections-forest-c5-storage-independent-authority-boundary.md`).
B5d native disposable DAC is not at-rest encryption or independent rollback
resistance. No UI controller can turn an owner-filter or a local backup into
a grant. This fixture does not alter Runtime or the existing B1/B3 APIs.

## Actual rehearsal

`tests/forest/log_cabin_rehearsal.py` is a test-only helper, not a daemon,
general backup command or app import. It accepts already-open private fixture
SQLite connections, compares to the original B1/B3/B4f bootstrap schema, pins
all of the small synthetic owner/Tree session set by original identity,
revision and state before body access, bounds rows/pages, checks SQLite
integrity/foreign keys and the existing B4d/B4f attempt lineage. Unknown
schema, attached databases, foreign sessions or changed revision refuse.

The actual SQLite online backup copies a consistent original journal with
open WAL into an empty, distinct fixture file. A second independent audit of
the copy and the original compares the full bounded canonical snapshot digest
and counts. The test host persists the bounded synthetic metadata receipt
to a new private fsynced JSON file. Strict receipt decoding checks an
independently retained exact fixture scope, schema and cardinality; malformed,
duplicate or mismatched fields and changed digest are refused. This is
unkeyed consistency evidence, not a signed production manifest or an
independent trust root. Reopen closes the sealed file, discards the original
in-process receipt, opens the Cabin read-only, verifies the separate receipt,
then creates and audits a third distinct empty file. Never overwrite an
occupied target or restore over the source.

Real tests use one committed, one aborted and one still RESERVED synthetic
original B3 attempt. B1 PAUSED becomes OPEN only on the explicitly reopened
copy and its revision advances exactly; the original and Cabin stay PAUSED.
M4 yields the same original public messages/IDs across pages, stale revision
refuses, ARCHIVED stays terminal. The copied RESERVED original remains
FOREST_RESERVED, UNKNOWN_HOLD and no retry even when the subsequent original
source aborts; actual B3 duplicate exchange refuses before the fake transport
is called. Existing local terminal event identities and model/provider
provenance survive. Changed source during backup, corrupted Cabin, aliases,
occupied targets, foreign/stale scope and unknown schema fail closed. No
private records or models are read, no destructive fixture operation beyond
ordinary test-owned temporary directory cleanup, no live source restore.

    python3 -B -m unittest discover -s tests/forest -p 'test_log_cabin_rehearsal.py' -v

## Remaining owner decisions / actual Leaf lifecycle

1. Runtime exposes an exact completed original or an intentionally saved
   development transcript receipt, never UI display rows as storage authority.
   Current development chats retain ephemeral history; this test does not
   change that path.
2. Spirit/Connections and the operator resolve exact local original/target,
   independent store identity, retention, protection, custody, protection
   against substitution/rollback and explicit restore rights. A flash drive,
   another local isolated store or NAS can be a deployment choice, not a
   mandatory topology or a granted authority.
3. Mind's future Leaf writer must preserve separately approved source/version,
   semantic identity, expected revision, provenance and user/operational
   generation; no silent promotion from chat, correction overwrite,
   duplicate creation, cached grants or speculative learning. Loose/Sturdy
   priority and Never Reabsorb are independent from physical storage
   location or derived cache shedding.
4. Only a real authenticated committed/retired Leaf reference may be
   presented to Trash/storage/restore under that owner's lifecycle contract.
   A recoverable entry must remain distinguishable from current use,
   retirement, destruction, failed recovery, unknown replica coverage and
   unresolved original effect. Do not route Leaf deletion through generic
   file Trash, cascade from dependency refusal, or claim complete erasure
   without independently qualified coverage and authorization.

This is intentionally not production backup, authentication, encryption,
independently verified recovery, live restore, Leaf storage or a second
canonical journal. No NAS setup, hardware probing, account/permission
changes, broad file scans or network required for the fixture.
