#!/usr/bin/env python3
"""Static contracts for the neutral reusable surface frame."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COMPONENT = (ROOT / "components/SurfaceFrame.qml").read_text(encoding="utf-8")
QMLDIR = (ROOT / "components/qmldir").read_text(encoding="utf-8")


def require(text: str, needle: str, message: str) -> None:
    assert needle in text, f"{message}: missing {needle!r}"


for needle, message in (
    ("default property alias contentData: contentHost.data", "arbitrary child-content slot"),
    ("property color fillColor: Colors.black", "default workbench fill"),
    ("property real fillOpacity: 1.0", "independent fill opacity"),
    ("property bool fillVisible: true", "independent fill visibility"),
    ("property color borderColor: Colors.cyan", "default accent border"),
    ("property real borderOpacity: 1.0", "independent border opacity"),
    ("property real borderWidth: 1.0", "canonical one-pixel frame default"),
    ("property bool borderVisible: true", "independent border visibility"),
    ("property real radius: 0", "square-first radius contract"),
    ("property bool clipContent: false", "opt-in content clipping"),
    ("readonly property Item frameSource: frameVisual", "clean border effect source"),
    ("readonly property Item fillSource: fillLayer", "clean fill effect source"),
    ("readonly property Item contentItem: contentHost", "content-host exposure"),
    ("opacity: surfaceFrame.fillOpacity", "fill-only opacity"),
    ("radius: surfaceFrame.radius", "shared fill/frame radius"),
    ("clip: surfaceFrame.clipContent", "content clipping must not require clipping the frame"),
    ("surfaceFrame.borderColor.a * surfaceFrame.borderOpacity", "border-only opacity"),
):
    require(COMPONENT, needle, message)

require(QMLDIR, "SurfaceFrame 1.0 SurfaceFrame.qml", "component registration")

for forbidden in (
    "MouseArea {",
    "DropShadow {",
    "SafeDropShadow {",
    "RectangularShadow {",
    "TapHandler {",
):
    assert forbidden not in COMPONENT, (
        "SurfaceFrame must remain structural and non-interactive/effect-neutral: "
        + forbidden
    )

assert "margins:" not in COMPONENT, (
    "SurfaceFrame must not own section padding; that belongs to composition/SectionFrame"
)
assert COMPONENT.count("Rectangle {") == 2, (
    "SurfaceFrame should contain only its independent fill and border visuals"
)

# Opt-in geometry must not replace the two stable visual source objects or
# silently claim nonrectangular clipping for generic content.
for needle in (
    "property real chamferCut: 0",
    "readonly property bool chamfered: effectiveChamferCut>0",
    "component ChamferContour: Shape",
    "surfaceFrame.effectiveChamferCut-(2-Math.SQRT2)*inset",
    'color: (surfaceFrame.chamfered || surfaceFrame.customContour || surfaceFrame.rectangularFillCutouts) ? "transparent" : surfaceFrame.fillColor',
    "border.width: (surfaceFrame.chamfered || surfaceFrame.customContour) ? 0 : surfaceFrame.borderWidth",
    "active:surfaceFrame.chamfered && fillLayer.visible",
    "active:surfaceFrame.chamfered && frameVisual.visible",
    "clip: surfaceFrame.clipContent",
):
    require(COMPONENT,needle,"opt-in structural chamfer")
assert COMPONENT.count("PathLine {")==8
for needle in ("property bool ellipse: false", "property int polygonSides: 0",
               "component CurvedContour: Canvas", "active:surfaceFrame.customContour && fillLayer.visible",
               "active:surfaceFrame.customContour && frameVisual.visible", "Contour.path(ctx,width,height,isEllipse,sides,actualWidth/2)"):
    require(COMPONENT,needle,"opt-in independent ellipse/polygon contour")

# Rectangular fill cutouts reveal lower composition without masking the
# content host, the border or any nonrectangular contour.
for needle in (
    "property var fillCutouts: []",
    "readonly property bool rectangularFillCutouts: radius===0&&!chamfered&&!customContour",
    "active:surfaceFrame.rectangularFillCutouts&&fillLayer.visible",
    "sourceComponent:CutoutBackdrop{color:surfaceFrame.fillColor;cutouts:surfaceFrame.fillCutouts}",
    "property bool interiorGlowEnabled: false",
    "active: surfaceFrame.interiorGlowEnabled && surfaceFrame.visible && !surfaceFrame.chamfered && !surfaceFrame.customContour",
):
    require(COMPONENT,needle,"opt-in real fill cutouts and interior glow")
backdrop=(ROOT / "components/CutoutBackdrop.qml").read_text(encoding="utf-8")
require(backdrop,"fillRule:ShapePath.OddEvenFill","actual holes in backing fill")
require(backdrop,"cutouts.slice(0,8)","bounded contour inventory")
print("Surface frame contracts: PASS")
