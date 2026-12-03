✦︎✦︎✦︎ Meta Apollo Logos //

# NOTES & TASKS // Interaction plan V0

> STATE // Operator-directed requirements, proposed interaction details · 2026-12-03
> SCOPE // Improve existing workspace before external synchronization. No final visual design or implementation approval.

## User goals

- Professional, fast, accessible NOTES with nested folders, easy tagging, customization, images, diagrams and SVGs, not a text dumping ground.
- Operator and AI workers can edit shared material with controlled access; capture from conversations, future browser and Forest.
- TASKS has nested buckets/groups/subtasks and automatically derived progress; notes containing checklists become actually clickable rather than requiring source edits or returning to chat.
- Support company and personal work without putting private company content in public repository documentation.

## Interaction proposals

Reuse the existing Notes editor and task surfaces first. Improve folder tree/breadcrumb navigation, moving items, quick tag chips, keyboard focus, selection, shortcuts, search, favorites, and contextual formatting. Existing folder depth is bounded; do not silently change schema. NOTE / DOCUMENT / SOURCE are candidate experiences, not separate storage systems. Preserve drafts when closing, resizing, switching modes or navigating.

Proposed capture actions:
1. Paste into NOTES: preserve text/format and allow rendered checklist toggles.
2. Import into TASKS: preview recognized headings and nested Markdown task-list items, checked state and group structure; explicit confirmation creates validated local records.
3. Link to TASKS: retain the original report and associate checklist items with stable task IDs. Decide authoritative completion source; avoid two independent mutable copies.

Markdown recognition must handle indentation, mixed lists, code fences and malformed input without accidentally creating tasks from examples. Import is reversible or explicitly recoverable; repeated imports must not silently duplicate tasks. Provide actionable error feedback and preserve original content.

Progress proposal: count completed unique eligible leaf tasks over total eligible leaf tasks, roll up across nesting without double counting. Define empty, canceled, blocked, archived and weighted cases with operator before implementation. A note checkbox unrelated to TASKS remains local to the note.

## Rich content

Provide image/SVG attachment import, paste and export with safe rendering, size limits and clear missing-asset feedback. Preserve editable source where available; distinguish an image of a diagram from an editable diagram. Rich tables, code blocks, mathematical and presentation embeds are candidates. Investigate clipboard MIME formats and Qt document support. Never execute imported content or automatically fetch remote images.

## Acceptance scenarios

- Create nested folders, find and tag a note quickly, navigate without losing drafts.
- Paste an AI report with nested checked/unchecked items and code examples; render correctly, toggle checklist, save and reopen.
- Import selected items into TASKS, verify group hierarchy and progress; reimport without unintended duplicates.
- Link a report to tasks, toggle completion and see consistent progress after restart.
- Attach images and safe SVGs, verify offline reopening and export; malformed/oversized assets refused.
- Concurrent human/AI edit fixture detects stale revisions, preserves both drafts and supports explicit reconciliation; unauthorized delete refused.
- Verify keyboard, mouse, accessibility and responsiveness at existing chassis sizes; use Post-Apollo controls and semantic grammar.

No new visual colors, modes, schema or security policies are canonically selected by this plan. [Architecture](productivity-suite-architecture-v0.md) · [Roadmap](productivity-suite-roadmap-v0.md).
