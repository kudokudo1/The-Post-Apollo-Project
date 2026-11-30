# 🏥💜 ApolloHubW // B8 Notes backend contract

**Status:** B8 source implemented on GitHub `main`. Automated CI and on-device storage verification are distinct from UI implementation and operator acceptance.

**Scope and ownership:** This is a *small personal notebook inside ApolloHub*, not **The Study**, Forest, a cross-project note bank, a Hospital record, or an existing To-do. Do not migrate or conflate any of those data sources. The B8 backend does not touch `shell.qml`, app widgets, `ApolloHubStore.layoutJson`, To-do data, or other worker-owned UI.

## Implementation and persistence

- `services/hub/ApolloHubNotesPolicy.js`: pure v1 schema, validation, stable IDs, optimistic revision checks, and compact display projections.
- `services/hub/ApolloHubNotesStore.qml`: the **one** native Quickshell singleton, registered by `services/hub/qmldir`, which loads and saves the user's notes.
- `Quickshell.dataDir + "/apollo-hub-notes-v1.json"`: user-local JSON file, separate from `apollo-hub-todo-v1.json` and `apollo-hub-layout.json`.
- `FileView` uses `atomicWrites: true`, `blockWrites: false`, `watchChanges: false`. The file is not created until the user deliberately creates a note.

N1 candidate bounds: 100 notes, 120-character title, 65,536 UTF-16 code units per plain-text body including newlines, and the existing 1,048,576-code-unit serialized source limit. The exact serialized document is checked before admitting create/update or staging a write. Existing v1 records remain readable; older builds reject records above their original 8,192-unit limit, so export or retain the newer reader before rollback. Stable IDs increment monotonically (`n1`, `n2`, etc.) even after deletion.

An example on-disk record (illustration, **not** preloaded):

```json
{
  "version": 1,
  "nextId": 2,
  "notes": [
    {
      "id": "n1",
      "title": "Example",
      "body": "A personal quick note.",
      "revision": 1,
      "createdAtMs": 1000000,
      "updatedAtMs": 1000000
    }
  ]
}
```

## UI integration contract

`import qs.services.hub` exposes the singleton `ApolloHubNotesStore`.

For the Notes mini-card, read `ApolloHubNotesStore.snapshot`. It contains:
- `state`: `loading`, `empty`, `ready`, `saving`, `error`, or `unsupported`.
- `writable`: true only when state is `ready` or `empty`.
- `error`: an error code when unable to load, persist, or understand the file.
- `total`: number of confirmed notes (zero on unavailable/unsupported sources).
- `items`: most-recently-edited first, each `{id,title,preview,revision,updatedAtMs}`. Preview is at most 160 flattened plain-text characters.

To open an editor for an existing note, call **`ApolloHubNotesStore.getNote(id)`** while storage is ready. It returns a detached `{id,title,body,revision,updatedAtMs}` or `null` when unavailable. The UI maintains its own temporary text fields; typing must **not** change the file.

Supported explicit actions:

```qml
ApolloHubNotesStore.createNote(title, body)
ApolloHubNotesStore.saveNote(id, expectedRevision, title, body)
ApolloHubNotesStore.deleteNote(id, expectedRevision, true)
ApolloHubNotesStore.reloadFromDisk()
```

**Each mutation returns `true` only when an asynchronous save has started.** The UI must distinguish `saving` from saved. Successful `onSaved` advances the confirmed document to `ready`/`empty`; `onSaveFailed` sets `error` and never presents unsaved text as committed. The mini-card should disable editing during `saving`, and the editor should retain unsaved text if saving fails.

A note's `revision` increases after a completed edit. `saveNote()` and `deleteNote()` require the currently loaded revision. A stale edit or stale deletion cannot replace more recent content. Deletion additionally requires explicit UI confirmation, not merely clicking a row. Display note text using `Text.PlainText`, not rich-text interpretation of user-provided content.

## Corruption and access safety

A **missing file** means an initially empty notebook, without automatically writing a replacement. Malformed JSON, duplicate IDs, invalid timestamps/revisions, or unsupported version fail closed. **Do not silently reset or migrate corrupted notes.** A failed save preserves the previous confirmed document and locks writes until deliberate user recovery/reload.

B8 is intentionally **single-writer** and does not pretend to support concurrent external edits, cloud storage, cross-device sync, autosave, note version history, content search, Markdown rendering, AI summaries, notifications, or calendar integration. `atomicWrites` protects a single file replacement; it is not a transactional database or a backup strategy.

## Verification and rollout

- `tests/hub/test_apollo_hub_notes_policy.cjs` executes production policy on create/edit/delete, revision conflicts, multiline text, malformed files, capacity, and display privacy.
- `tests/hub/test_apollo_hub_notes_store.py` guards read-only initialization, one file writer, absence of autosave/background actions, and sibling service boundaries.
- `.github/workflows/apollo-hub-notes.yml` runs both in CI.

**Desktop acceptance pending:** Confirm first-load missing-file behavior, deliberate create/edit/save, deletion confirmation, revisions after reopening, corrupted-file protection, and notes surviving a Quickshell restart. Source-level checks alone do not prove that the installed Quickshell version writes FileView atomic files correctly.

**No local machine files, running services, or live Quickshell process were changed by the GitHub implementation.**

## N1 // TASKS Notes capture

Operator-approved dedicated NOTES mode shares the same ApolloHubNotesStore and ApolloHubNotesMini. It is not a task description and does not enter TASKS recovery or synchronization. The visible Notes save indicator is indeterminate and follows the actual store saving state. Plain Markdown source is preserved (LF normalization as before); rendered Markdown, full content search, import/export, independent file writes and graph relationships remain future work. No new store, migration, automatic publication or protected access.

## N1b // Reading and retrieval

TASKS-only fullNotebookMode adds bounded case-insensitive title/full-body search of confirmed notes, source clipboard copy and an explicit inert Markdown reading view (headings, emphasis, inline/fenced code, lists, quotes and separators). Unsupported Markdown remains visible as source-like text; no active URLs, remote images or embedded HTML. Rendering is unloaded when hidden. No new writer, automatic writes or note-content disclosure. The Hub compact layout remains unchanged. Full Markdown fidelity, links/backlinks and file import/export remain future work.

## N1c // Portable Markdown files

TASKS NOTES IMPORT selects one UTF-8 `.md` or `.markdown` file and opens a new unsaved draft. EXPORT MD copies the exact current editor body to a new explicitly selected Markdown file; it does not save the notebook or add the title to the body. File transfer uses an on-demand optional Qt dialog and a bounded local Python helper with JSON over stdin/stdout. Existing paths (including symlinks) are refused; new files are published exclusively with private mode, no automatic overwrite or retry. Imports reject nonregular, oversized, changing or invalid UTF-8 sources. Line endings and optional BOM normalize on import. No protected recovery, automatic import, background scanning, network or second notebook writer. Native picker/clipboard/rendering still require operator acceptance.

## N2a // Nested local folders (candidate; depends on N1c)

Folder records use stable fN IDs, parent references, bounded depth 8, max 100 folders and 80-unit sibling-unique names. v1 remains readable and unchanged on load; explicit first folder creation upgrades the same atomic notebook to v2, preserving every note ID, title, body, revision and timestamp. A v1-only reader refuses v2 instead of discarding folder metadata. Back up/export before downgrade. TASKS full notebook exposes hierarchy, root/up navigation, create/rename, confirmed empty-only deletion, recursive note counts, and explicit saved-note moves with revision checks. Search remains global and shows folder path. Hub still shows all notes and creates at root, and edits preserve folder assignment. No cascade deletion, filesystem folders, folder reparenting, new database, protected access or implicit write. Existing 100-note and aggregate serialized bounds remain; scalability and independent document storage are separate milestones.

## N2b // Tags and favorites (candidate; depends on N2a)

Explicit metadata save upgrades the same notebook to v3, preserving all existing record identities, folders and bodies. v1/v2 remain readable without migration on load; older readers refuse v3. Tags are case-folded, comma-separated on input, max 12 unique tags per note, max 32 UTF-16 units each. Favorites are a boolean, not a duplicate note. TASKS saved-note TAGS panel allows explicit revision-bound metadata save; global favorites filter and #tag exact search combine with existing search. Metadata survives title/body edits and folder moves; Hub does not expose new controls but preserves metadata. No changes to Markdown export body, no AI access, no new writer. Folder and notebook bounds remain; native acceptance pending.

## N2c // Document relationships and backlinks (candidate; depends on N2b)

One directed relationship is stored as a stable note ID in the source note (max 32 outgoing, no self-links, duplicates or unknown targets). Backlinks are computed from the same edges, not duplicated records. First explicit link save upgrades v1/v2/v3 to v4; load never rewrites legacy data. Renames, folder moves, tags and body edits preserve links. Deleting a linked note is refused until all inbound and outbound links are explicitly removed, avoiding silent loss of other documents’ relationships. TASKS LINKS allows local title search, explicit LINK/UNLINK, related list and opening a connected clean saved note; unsaved body edits must be saved/discarded before navigation. No URL opening, network access, inline Markdown link parser, automatic link creation, cross-notebook identity or graph editor. Markdown export still carries source body only, not graph metadata. Older readers refuse v4. Same atomic writer, native acceptance pending.

## N2d // Star-shaped knowledge graph

TASKS NOTES GRAPH is a read-only, on-demand visualization of the existing confirmed compact note projection. Ordinary notes are four-point stars; saved favorites are five-point stars. No extra persistent metadata or schema upgrade. Stable note IDs determine a deterministic concentric arrangement with bounded spacing; arrows show directed relationships. Selecting a node highlights outgoing (cyan) and incoming (magenta) edges; favorite gold and ordinary white preserve shape semantics, selection cyan. A selected note can be opened explicitly; the graph never writes links or notes. All existing notes, including disconnected ones, remain visible. Drag to pan where the constellation exceeds the viewport; PREV/NEXT provide alternate node selection. Rendering is event-driven and unloaded when hidden. Native desktop layout and interaction acceptance pending. No live force simulation, zoom, graph export, network, or AI access.

## N3g // Durable JSON writer admission

Replaces the direct FileView writer with the single NotesJsonWriterBridge process. The active JSON notebook path and existing UI/model remain unchanged. On startup/explicit reload the process acquires a kernel flock and reads the exact source hash. Each save checks durable JSON ownership and exact preimage hash under the same lock, independently validates the candidate, atomically replaces and fsyncs the source, and confirms readback before publishing. A missing marker after lock initialization, frozen/unknown marker, or SQLite candidate artifacts refuse JSON admission. An offline freeze primitive is implemented but not exposed to the UI or CLI. No SQLite cutover, automatic unfreeze or fallback. Requires all old shell processes to be stopped before any future activation; advisory locks cannot control older binaries or malicious same-user writers. Native startup/save acceptance pending.
