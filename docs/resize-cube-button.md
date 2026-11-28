# ResizeCubeButton // V14-A

The Tesseract (`ResizeCubeButton`) is the operator-approved default for new
ordinary window and popup resize controls. Its V14-A floating-chevron artwork
is unchanged. It matches the shared CloseButton footprint (34×32px, 17:16 ratio).
Existing directional `ResizeButton` consumers remain compatible until their
owner-scoped migration; preserve direction-specific controls where a single
cycle would lose behavior. This component is presentation/input only.

```qml
ResizeCubeButton {
    available: resizeAvailable
    selected: resizePopup.visible
    onLeftClicked: resizePopup.visible = !resizePopup.visible
}
```

The example names are caller-owned. This component does not open a popup, cycle
levels, change focus or resize any window on its own. It inherits normal input,
hover/press/selected, availability, keyboard-navigation and accessible activation
from ActionButton. Legacy consumers remain left-click-only; opt in with
`managementEnabled: true` to receive `resizeStepRequested(delta)` and
`menuRequested()`. Left/right click and vertical wheel request bounded size
steps; middle click or a held left press requests the menu, without a release
resize after the hold. A wheel detent is 120 angle units. No second mouse
handler. The owning widget implements the resize and menu actions. Use actual open
state for selection if it opens a surface.

The V14-A path order is canonical: preserve rear vertical behind inner top,
cyan back-right and magenta front-bottom junctions, outer foreground above
the inner cube. Exact geometry and 110-degree floating chevrons are preserved.
The prototype swatches are replaced with the existing Colors.qml values
(magenta #C74EC7, cyan #55CFCA, yellow #F2BE4E). Magenta border and magenta
perimeter persist; standard interaction fills are retained. A narrow dark
contrast backing is shown only on bright fills. The separate three-color
halo is drawn from the same strokes and viewBox beneath the unmodified core.
The shared artwork occupies the full allocation (iconScale 1.0); all three
SVG planes share a tighter -6 -3 76 76 viewBox with room for the halo.
The V14-A coordinates, stroke widths and stacking remain unchanged. At 28px,
the colored core is approximately 23px across, rather than the previous 12px.
No detached effect sources, per-frame timer, or new resize engine. Static
SVG rings approximate a soft halo; native appearance is subject to operator
acceptance. The core SVG is authoritative; keep glow and contrast geometry
synchronized and run the regression check before edits.

Verify with `python3 tests/components/test_resize_cube_button_contract.py`.
Native QuickShell inspection at compact, native 34×32 and enlarged sizes and interaction/availability/keyboard
checks remain necessary. No widget migration or automatic size action in this PR.

## Tesseract contextual menu pilot

`TesseractMenu` inherits `SoulPopup` and uses `SoulPopupText`, the shared
process-information chassis and glow recipe. Prism supplies three real size
levels and owns the open state, bounded stepping and selection. Escape closes
the menu before the widget; closing the widget closes the menu. The menu
is an in-window overlay, not a new desktop window. V2 uses the shared cyan
header divider from Soul S2a, a rotated SelectorSlider STEP control with
owner-acknowledged detents, and a SoulButton that reveals contextual help.
The inner header Tesseract opts into the same quick gestures as Prism; its
left/right/wheel actions resize that popup, and middle/hold creates a child
TesseractMenu lazily through Loader. Each child targets its immediate owner;
full mode fills the immediate containing surface (Prism for the first menu).
Descendants unload on parent close; Escape unwinds deepest first. There is
no hardcoded nesting count, but actual usable space bounds readability.
Other SoulPopup consumers retain legacy cycle behavior until opted in. Position, movement, lock and respawn remain explicitly
unconnected pending the real widget-management backend; no fake toggles or
persistence writes. Existing SoulPopup callers retain their legacy behavior.
