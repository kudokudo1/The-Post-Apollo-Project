# Notes RED // native title and tag entry

Exact main `44f1ea283425b09f631038e09b7fbc7989d1e4d8`. No overlap with Orange storage work. Existing catalog, relationship query, folder-name and task entry were already shared.

## Implementation

- The remaining two direct compact text inputs in the actual Notes widget (title and tags) now mount the existing native `PromptCompactInput`. Body TextEdit, rich READ/formatting, widget structure and all storage/permission owners are unchanged. All five Notes compact fields now use the shared native control directly or through PromptTextEditor.
- Compact strict names still reject separators. These two mounts intentionally admit their original raw native text, preserving caller-side title and tag validation, no hidden normalization. Original cap (title 120, tags 512), exact draft, case/whitespace parsing, dirty checks, title Enter, tag Enter no-op, and two-stage Escape/discard remain owner-controlled.
- Shared native control configures original/native caret versus decorative shared caret. Title and tags retain the native caret (no new animation), original caller palette and font; tags retain native platform selection colors. Other existing clients explicitly supply their palette and keep decorative cursor. Existing title context menu retained. Full Notes tag field additionally admits the same local clipboard menu, no automatic save or external routing. Compact Hub does not gain this menu.
- No protected/encrypted views, other widgets, placement, data owner, permission or Yellow changes.

## Native witness

Actual production Notes component with an injected synthetic owner. Same tests pass for exact base Notes source and candidate (temporary alternate test filename only, removed afterward):
- Title raw CRLF admission but invalid save refusal, exact Unicode clipboard, unchanged owner trim, pending disable and retained draft, rejection/failure retention, confirmation-only clear, existing revision/body-preserving update, two-stage Escape and focus.
- Tags exact raw CRLF and comma input, existing lowercase/trim parser, Enter does not save, duplicate refusal, two-stage Escape retains first draft, explicit owner metadata write with exact ID/revision/tags/favorite and confirmation; title and tag max caps and dirty-content guard.
- Candidate-only actual right-click tag copy/paste retains raw separators and does not submit. Native measurements match exact base: title 513×30 Gohu 15 / magenta-black selection; tags 614×24 default platform font/selection; both native caret delegates null. Tag style verified against native platform TextInput rather than a new hard-coded palette.
- Existing query owner, RED strict/default multiline, lean original prompt package, T1 native selection, Notes READ, Tasks actual owner, 31 Forest launcher and Notes/Hub/editor sources PASS.

Hosted workflow extended. No live machine, user data, merge or deployment.
