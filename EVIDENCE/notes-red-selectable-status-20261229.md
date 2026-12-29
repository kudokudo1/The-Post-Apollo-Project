# Notes RED // final bounded plaintext status surface pass

Exact main `44f1ea283425b09f631038e09b7fbc7989d1e4d8`. Independent of pending compact title/tag #5482 (`8813cefe0312`): local merge-tree computed cleanly, and disposable combined-tree native status and title/tag owner tests both PASS. It uses the existing T1 SelectableGohuText and TextInteractionMenu unchanged.

Four existing noninteractive plaintext Notes labels opt in in full Notebook only: catalog page count/position, metadata heading, tag validation/help (including exact invalid-tag message), relationship empty/no-match status. The relation pager contains only controls, so no new summary or layout is invented. No row label or popup/button/control is converted; protected labels and rich document editor remain untouched. Compact Hub retains existing nonselectable behavior.

Actual ApolloHubNotesMini native Qt fixture with synthetic local/paged owner:
- For each actual label compare original AutoText/nonselectable rendering to PlainText/selectable idle rendering in the same viewport: pixel equality. Actual pointer drag-selected all text, Ctrl+C exact, Cut/Paste refusal, Escape clears surface selection.
- Catalog page narrow fixture forces elision: explicit COPY WHOLE copies complete original visible source, mutation actions disabled. Neighboring genuine Prev/Next pointer events invoke original owner direction exactly once each.
- Tag validation/error selectable while adjacent raw tag draft remains unchanged, first Escape clears surface selection without arming metadata discard. Help status updates clear stale selection. No writer calls.
- Relationship no-relationship/no-match messages select/copy exactly; overlay is destroyed when actual relation rows appear. Compact Hub opt-out destroys all new selection layers.
- Existing T1/RED/query/READ/Tasks/Forest/Hub/editor suites pass. No new external routing, permission, store, layout, user data, live install or merge.

This closes the remaining plainly useful noninteractive Notes status surfaces without redesigning interaction. Further widespread propagation or clickable row selection is a separate decision.
