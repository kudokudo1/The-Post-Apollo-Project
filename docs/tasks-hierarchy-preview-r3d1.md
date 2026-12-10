# TASKS R3d.1 // Isolated hierarchy preview

Patient: The-Post-Apollo-Project. External DOC-compatible continuity; live registration unverified. Main c8c927ca9e01fc8428a2be6f54d3807c936e717f. #3590 merged, 2/2 workflows and raw logs 8/8 migration tests passing.

## IMPLEMENTATION
Unmounted QML pane consumes injected preorder projection rows, with local collapse state and stable-ID selection. Uses existing ActionButton, TaskGlowText, Colors and NeonScrollBar. Collapsing a parent selects nearest visible ancestor without writing source. Nested collapse state survives expansion. Bounds indentation in compact width. No store or mutation callbacks.

## HOW TO USE
Not mounted in TasksW. Source/parser CI only. Future isolated Qt harness must supply rows and exercise native interaction before integration.

## VERIFY
Four navigation test groups and QML parser plus writer inventory. CI pending. Native runtime not yet verified.

## WATCH OUT FOR
No live data, editing, progress bars or contextual mutation controls yet. Preview glyphs and spacing are provisional. No new mode, no production authority, no storage activation.

## NEXT
R3d.2: run actual QML pane with synthetic projected data, verify compact/expanded geometry, pointer/keyboard navigation, scroll and selection. Then add contextual controls using injected candidate-only actions.

## DECISIONS
Use existing components and cyan/magenta/yellow semantics; no new shared component. Production mount and migration remain gated.
