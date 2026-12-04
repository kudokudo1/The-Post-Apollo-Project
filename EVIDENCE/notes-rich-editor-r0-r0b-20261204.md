# NOTES // R0 and R0b feasibility evidence

Date: 2026-12-04. External Hospital-compatible DOC, Productivity Suite planning/isolated test scope; live registration unverified.

- R0 #3328, head f5e456a7674b2e4a955ef374df86b95aec57201e, run 47195283801: 8/9 native probes passed; QML Python enum conversion error; custom color/font size lost in Markdown but retained in tested HTML round trip.
- R0b #3333, head 5540dbcbaba1c7b686e0becb6a55c20d65fbd7d9, run 47231894653, job 144700855103: raw logs confirm 9/9 native and 4/4 interaction probes; both workflows successful. Qt 6.10.1 offscreen software backend, not installed Quickshell. 61,213 ASCII input characters, 92.69 ms parse/layout/serialize; one observation, no performance budget or byte fidelity claim.
- Actual input tests: mouse focus + Ctrl+A + Bold button, adjacent Task button toggled both directions, keyboard typing undo/redo, disposable Markdown file reopen. Bold is tested only on a simple paragraph; verification reparses serialized Markdown, not pixel-level formatting. Task toggle uses fixed fixture text, not inline marker hit testing, duplicate identity or general parser. File reopen is not production durability.
- Native resource denial test only covers synthetic override and two references; no security certification. SVG rendering and safe attachment lifecycle remain open.

## Next discriminating experiment
Use an isolated QML rendered checklist projection with source-offset identities and exact mutation preconditions. Test multiple identical labels, nested tasks, fenced examples, stale offsets, Unicode and state persistence. Keep original source outside the rendered view; do not rewrite a whole document from rendered text for one checkbox. Consider a native bridge only where measured QML limitations justify it. No live editor, storage, grants, migration, deployment or ownership transfer authorized. Reconcile Notes owner before integration.

The R0b regression gate is tightened in a later commit; the historical results above apply only to the named head, not subsequent changes.
