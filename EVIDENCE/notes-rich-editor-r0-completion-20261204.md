# NOTES // R0 completion and R1 integration checkpoint

Date: 2026-12-04. Patient The-Post-Apollo-Project. External Hospital-compatible DOC; no verified live Room/assignment registration or owner transfer.

## VERIFY

PR #3333 head 9520a08d4da0c071737098f106b5adfd6b916b81, [run 47431159842](https://github.com/kudokudo1/The-Post-Apollo-Project/actions/runs/47431159842), job 145384498713: raw logs show 29 individual passes, zero failures; both workflows successful. R0/R0b/R0c/R0d/R0e are verified only within synthetic Qt 6.10.1 offscreen scope. See companion evidence files.

R0e: six groups pass, including custom font size/color restored with existing bold, Markdown source and checklist/table semantics retained, fresh envelope reopen, stale source hash rejection, invalid spans and UTF-16 surrogate boundary rejection. This demonstrates a possible Markdown-plus-metadata representation, not a format selection. No edit rebasing, parser-version fidelity, general layouts or collaboration tested.

## R1 preflight

Pinned main 04c3a2a4a2d5536ea4f73257e72163380114bb71. Relevant blobs unchanged from prior audit:
- widgets/hub/ApolloHubNotesMini.qml 70c92ad101ba7008b444f0fc33322924cac7d868: plain source draft, explicit READ loader, dirty detection against openedBody, explicit saveDraft at line 385 and store.saveNote at 401.
- services/hub/ApolloHubNotesStore.qml 8d8b8421d20111514f4c0f3607b8dcc70cee7e53: existing JSON writer interface.
- services/hub/NotesRecordEditorAdapter.qml 20fe07b7e7adac52ca4eb83fc8b6fb13c203d062: same saveNote signature, liveWriteReady false.
- widgets/TasksW.qml e386a404d52ccb8fa25b79e5771d2353a86811ec: fullNotebookMode and existing shared singleton.

Open Notes-title issue search returned no results; absence is not proof of ownership or no concurrent work. Existing owner confirmation still required before editing shared production files.

## Proposed R1 order (not activated)

R1a: isolated adapter-compatible preview/draft pilot. Render ordinary content alongside individually actionable checklist items; use source preconditions and stable draft identity. Preserve exact text, explicit SAVE, dirty/discard behavior, revision rejection, pending/error state, existing import/export and bounded preview. Test duplicate labels, nested/fenced lists, source changes, toggling while pending, reopen, and no implicit store calls. Avoid general rich editor rewrite or another writer.

R1b: after owner coordination, integrate the tested control into the existing fullNotebookMode READ surface; preserve Hub mini behavior and existing save seam. Native Quickshell interaction, layout, responsiveness and operator acceptance required separately.

R1c: formatting toolbar and richer content. Evaluate actual Qt Quick document bridge and source edit mapping before selecting representation. R0e offsets cannot safely rebase automatically. No automatic metadata loss.

R1d: attachment storage and lifecycle contract with Notes owner; bounded types, safe SVG policy, missing asset state, import/export, crash recovery, retention and deletion. R0d fixture is not a production sanitizer or durable writer.

R1e: AI access through approved scoped operations; no direct filesystem writes or new grant authority. Coordinate Universal Connections and existing storage owner.

## DECISIONS

QML-first for basic checklist workflow is recommended; no native extension ruled out for richer editing. No schema migration, live activation, merge or workstation changes authorized by R0 evidence. R1 production integration remains gated on ownership and operator review. Next safe work is isolated R1a adapter-compatible pilot, or owner handoff to existing editor worker. Keep PR #3333 test-only.
