# Red — canonical ordinary-text document selection

The primary activation point is the shared `GohuText` renderer, not a
widget-by-widget label replacement. All ordinary visible GohuText in a
managed `WindowPanelFrame` now discovers the nearest chassis document
scope and joins it automatically. The existing per-label
`SelectableGohuText` joins that scope when eligible, retaining its
standalone fallback where there is no owning chassis or where truthful
native selection is unsupported. Existing deliberately authored document
readers retain their explicit owner and ordering, without duplicate fragments.

- One document owner per visible managed chassis; visual tree order is
  calculated from exact parent's child indices, not asynchronous loading
  order. Logical offscreen rows can join the range where their visible tree
  is still mounted; collapsed, inactive, disabled, transparent or unrelated
  widgets do not join.
- Raw GohuText remains exactly the original Text renderer. A lazy fragment
  uses native selection geometry only when a pointer/range requests it.
  No always-resident TextEdit for every ordinary label. Precise proven
  endpoints are copied as actual partial text; ambiguous formatted/fitted
  labels use only their admitted visible plain value. No source HTML or
  hidden elided content is copied.
- `documentSelectionRole` defaults to `auto`. The central ActionButton and
  ModeButton explicitly admit their ordinary semantic label; actual
  physical/hold/destructive/glyph controls, slider/dial/joystick, prompt
  editors and menu-internal glyphs are excluded at their shared component.
  An existing right-action button keeps its right click; context Copy is
  available from selected ordinary prose or a left-only label. Owners may
  set `exclude` on protected or gesture-bearing content and
  `owned` on their explicitly registered reader boundary. Native TextInput
  and TextEdit are never scraped; they retain their own editor selection.
- `NeonScrollPaneV2` dedicates mouse-left dragging to reader selection when
  its automatic document scope is active. Its canonical wheel/trackpad,
  touch and physical rail still scroll. A genuine panning instrument can
  set `documentMouseSelectionEnabled:false`. The scope never globally
  intercepts pointer events.
- Copy is strictly local by default. An already approved public guide
  callback can be used only when every selected fragment is explicitly
  draft-eligible. No external search, save or send is triggered.
- The chassis retains its window-focus/keyboard policy. Ctrl+A/C works
  in a focused owner; a mouse-only window can use context Copy without
  silently acquiring the compositor keyboard. The remaining legacy
  unmanaged native window types and non-GohuText renderers are not
  silently converted; they need an explicit shared document host or
  equivalent owner integration, not thousands of label substitutions.

Verification: actual managed frame raw labels, unchanged idle pixels,
partial and aggregate pointer selection, actual ordinary action clicks,
protected/owned/editor exclusions, actual previously unconverted Finance
Market and Tomograph overview, and existing Creator Soul, Forest, Finance
and Canvas/Draw control regressions. Private Sway virtual-pointer matrix
targets the actual full FinanceW and TomographW windows rather than relying
only on QtTest events.
