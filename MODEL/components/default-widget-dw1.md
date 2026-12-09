# Default widget // DW1 technical contract

Operator direction, 2026-12-09. Additive foundation; no existing widget migration or runtime activation.

`DefaultWidgetFrame` composes the existing WindowPanelFrame, CrossCloseButton, ResizeCubeButton, TesseractMenu, SoulButton/SoulPopup and opt-in ReloadButton. Widget-specific content goes in its default body slot. The owning PanelWindow controls size, placement, input masks, focus, close behavior and all domain operations. Bind currentSize to acknowledged owner state; handle sizeRequested, closeRequested and optional reloadRequested. No second geometry owner, window, process, timer or storage writer.

DW1 defaults: close, contextual Soul, Tesseract menu and bounded size gestures. Reload is visible only when the owner explicitly supports it. Geometry readiness and dimension lock gate size requests. Closing context dismisses menus. Recursive menu ownership remains with existing TesseractMenu. Owners may call dismissMenus on Escape before their own close handler. Native UI acceptance is pending.

DW2: shared geometry adapter using existing position and spatial policies; preserve dock anchors, screen constraints and output identity. DW3: independent position/dimension locks. DW4: explicit geometry enrollment, version-compatible persistence and startup opt-in; reuse shell-owned store, never create one per widget. DW5: migrate Tomograph and Cherry individually with behavior and native tests. DW6: staged migration by owner. No automatic privilege, startup activation or desktop-wide rewrite. Existing specialist exceptions remain valid. Syntagma owns semantic grammar; this document owns technical composition only.
