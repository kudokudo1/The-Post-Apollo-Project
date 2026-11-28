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
from ActionButton. Left click only; no second mouse handler. Use actual open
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
