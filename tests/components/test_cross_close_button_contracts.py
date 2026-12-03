#!/usr/bin/env python3
"""Source contract for the ༒ CrossCloseButton (stock red ActionButton recipe).

This intentionally does NOT migrate any existing × callers.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
CROSS = (ROOT / "components/CrossCloseButton.qml").read_text(encoding="utf-8")
QMLDIR = (ROOT / "components/qmldir").read_text(encoding="utf-8")


def has(value: str) -> None:
    assert value in CROSS, f"missing CrossCloseButton contract: {value}"


assert re.search(r"(?m)^ActionButton\s*\{", CROSS)
assert "CrossCloseButton 1.0 CrossCloseButton.qml" in QMLDIR

# Contract shared with CloseButton: geometry, gaps, label metrics, input.
for value in (
    "implicitWidth: 34",
    "height: width * 16 / 17",
    "recommendedLeftGap: 7",
    "recommendedRightInset: 10",
    "recommendedVerticalClearance: 12",
    "labelPixelSize: Math.round(width * 20 / 34)",
    "labelCenterOffsetY: -Math.round(width * 2 / 34)",
    "contentPadding: 4",
    "acceptedButtons: Qt.LeftButton",
    'Accessible.name: "Close"',
    "signal closeRequested()",
    "onLeftClicked: crossCloseButton.closeRequested()",
):
    has(value)

# Exact code points, written as escapes so no editor strips U+FE0E.
assert re.search(r'(?m)^\s*label:\s*"\\u0F12\\uFE0E"\s*$', CROSS), "label escapes"
assert chr(0x0F12) not in CROSS and chr(0xFE0E) not in CROSS, "label must stay escaped"

# Stock red recipe plus exactly two override groups: the hover glyph, and the
# red-button press colors. Pressed glyph (stock black) and every opacity stay
# stock, and Close is never marked destructive.
allowed = {
    "accentColor": "Colors.red",
    "hoverForegroundColor": "Colors.red",
    "pressedFillColor": "Colors.red",
    "pressedBorderColor": "Colors.black",
    "pressedContentGlowColor": "Colors.red",
    "pressedSoftGlowColor": "Colors.red",
    "pressedWideGlowColor": "Colors.red",
}
color_or_glow = re.compile(
    r"(?m)^\s*(\w*(?:Color|Opacity|Enabled|Spread|Margin|Radius|Samples|BorderWidth)"
    r"|redActionFace|normalFace|destructive|trackLabelGlowLocally)\s*:\s*(.*?)\s*$"
)
found = color_or_glow.findall(CROSS)
assert sorted(k for k, _ in found) == sorted(allowed), found
for key, value in found:
    assert value == allowed[key], (key, value)
assert not re.search(r"(?m)^\s*destructive\s*:", CROSS), "Close is not destructive"
assert not re.search(r"(?m)^\s*pressedForegroundColor\s*:", CROSS)

assert not re.search(r"\b(?:root|window)\.close\(", CROSS)
for forbidden in ("MouseArea {", "DropShadow {", "RectangularShadow {"):
    assert forbidden not in CROSS, forbidden

print("CrossCloseButton source contracts: PASS")
