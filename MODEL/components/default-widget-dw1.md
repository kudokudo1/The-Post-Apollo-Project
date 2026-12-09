# Default widget // DW1 technical contract

Operator-approved reconciliation, 2026-12-09. WindowPanelFrame remains the canonical chassis. No second public frame type. Legacy contentData remains unchanged. New managed callers opt in using managed: true and provide managedBody: Component { ... }; WidgetChrome is an internal lazy composition, not a window or service owner.

Standard managed header: Soul, Prism, Tesseract, Cross Close; optional Reload only where the owner supports it. Prism uses the existing SoulPopup contextual visual-language view, never the global Projector. Owner supplies contextual explanations. Current size is acknowledged owner state; sizeRequested, closeRequested and reloadRequested are requests only. Existing window geometry, focus, masks and domain operations remain owned by the PanelWindow. No new services, timers or writers.

DW2: shared geometry adapter; DW3: locks; DW4: explicit enrollment, persistence and startup opt-in; DW5: Tomograph and Cherry; DW6: staged migration. No automatic activation. Native construction and interaction verification required before migration. Syntagma owns semantics; this is the technical contract.

## DW2 // bounded position intent

Managed callers may explicitly enroll position capability by providing positionSupported, geometryOutputName, geometryOutput, geometryArea and geometryFootprint (complete mapped surface, logical pixels). The canonical WidgetPositionPolicy calculates nine presets and rejects invalid or oversized geometry. The frame emits positionRequested(output,x,y) and positionResetRequested; the mounted owner alone validates output identity and commits through its existing spatial adapter. A request is not a native receipt. No new registration or routing authority; unsupported owners remain disabled. Existing sizeOptions/currentSize contract and direct gestures are retained. Actual owner binding, locks and persistence remain separate milestones.

## DW3 // independent locks

The frame exposes acknowledged positionLocked and dimensionLocked plus explicit lockSupported enrollment. Tesseract emits a pair of requested lock values; the owner must capture effective position on a new position lock, reject stale output or invalid bounds, and commit both preferences atomically. Manual position presets and dock reset are gated by position lock, size slider and direct gestures by dimension lock. Unlock requests remain possible when position becomes unavailable. Screen constraints can still force effective geometry. No persistence or startup behavior is activated. Nested menus keep independent authority. DW2 recovered here because PR #3490 merged into the DW1 branch after its main merge; verified main blobs lacked DW2.
