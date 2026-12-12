# TASKS R3f.2 // Standalone preview visual corrections

Base main de12f471d8fd586386e20ba7a47b1c3d455b98ff. Operator launched R3f.1 with PySide6 6.11.3 on Sway; screenshots 2026-12-11 show hierarchy, selection, resize, white editor/footer, tiny labels and excessive stretching/vertical gap. Native launch only accepted; transaction and visual acceptance pending.

## IMPLEMENTATION
Dark window and contextual panel; centered content maximum 680 logical pixels; progress rails maximum 240; progress text 9 -> 12, row labels 11 -> 14, contextual controls 12, title entry 14. Tree uses visible row height capped by available space, editor follows directly below, footer follows editor. Editor height tracks active controls. Shared components and production mount unchanged.

## VERIFY
Native Qt regression now checks window color, centered width bound, progress rail bound, readable count font, contiguous control placement and footer containment at 280x440, 1600x1000 and 360x560; existing transaction checks remain. CI pending.

## HOW TO USE
After green merge and normal operator-approved checkout update, close old preview and rerun existing launcher in ~/.config/quickshell with existing virtualenv. No reinstall or Quickshell restart.

## WATCH OUT FOR
Visual sizing is provisional; actual desktop retest required. Wayland focus warnings observed in original screenshot are not diagnosed or suppressed. No production activation, local changes or data migration.

## NEXT
Operator visual retest, then complete interaction checklist and native acceptance.

## DECISIONS
Constrain standalone test surface instead of changing compositor tiling or shared components. No storage policy changes.
