#!/usr/bin/env python3
"""Source contract for the ༒ CrossCloseButton (stock red ActionButton recipe).

Callers migrated from CloseButton must not override the glyph.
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
# Rollback: the glyph is defined once (the label line), the comment says how
# to revert, and the optical offset follows the glyph instead of the type.
assert CROSS.count("\\u0F12") == 1, "glyph must be defined only in the label"
has("ROLLBACK:")
# Measured per-pixel-size ink offsets cover every caller width; other sizes
# fall back to the 34px scale. Only the cross glyph is offset (rollback).
has("({ 14: -1, 15: -1, 16: -3, 17: -3, 18: -2, 20: -2 })")
has("labelCenterOffsetY: label.charCodeAt(0) !== 0x0F12 ? 0")
has(": -Math.round(width * 2 / 34)")

# Migrated callers never override the glyph (one-line rollback stays true).
for scope in ("widgets", "modules", "components"):
    for path in sorted((ROOT / scope).rglob("*.qml")):
        text = path.read_text(encoding="utf-8")
        for match in re.finditer(r"CrossCloseButton\s*\{", text):
            depth, i = 1, match.end()
            while depth and i < len(text):
                depth += {"{": 1, "}": -1}.get(text[i], 0)
                i += 1
            block = text[match.end():i]
            assert not re.search(r"(?m)^\s*label\s*:", block), (
                f"{path.relative_to(ROOT)}: per-caller glyph override")

# Stock red recipe plus exactly two override groups: the hover glyph, and the
# red-button press colors. Pressed glyph (stock black) and every opacity stay
# stock, and Close is never marked destructive.
allowed = {
    "accentColor": "Colors.red",
    "redActionFace": "!useStandardActionFace && !normalFace && Qt.colorEqual(accentColor, Colors.red)",
    "idleForegroundColor": "useStandardActionFace || redActionFace ? Colors.white : accentColor",
    "hoverForegroundColor": "Colors.red",
    "keyboardSelectedForegroundColor": "useStandardActionFace ? Colors.white : hoverForegroundColor",
    "pressedForegroundColor": "useStandardActionFace ? Colors.white : Colors.black",
    "selectedForegroundColor": "useStandardActionFace ? Colors.white : redActionFace ? Colors.red : Colors.magenta",
    "perimeterGlowEnabled": "(!useStandardActionFace || cursorPrimaryNotActivated)",
    "idleContentGlowColor": "useStandardActionFace ? Colors.red : accentColor",
    "hoverContentGlowColor": "useStandardActionFace || redActionFace ? Colors.red : Colors.orange",
    "selectedContentGlowColor": "useStandardActionFace || redActionFace ? Colors.red : Colors.magenta",
    "keyboardSelectedContentGlowColor": "useStandardActionFace || redActionFace ? Colors.red : Colors.orange",
    "pressedFillColor": "useStandardActionFace ? Colors.magenta : Colors.red",
    "pressedBorderColor": "useStandardActionFace ? Colors.magenta : Colors.black",
    "pressedContentGlowColor": "Colors.red",
    "pressedSoftGlowColor": "useStandardActionFace ? Colors.magenta : Colors.red",
    "pressedWideGlowColor": "useStandardActionFace ? Colors.magenta : Colors.red",
}
color_or_glow = re.compile(
    r"(?m)^\s*(\w*(?:Color|Opacity|Enabled|Spread|Margin|Radius|Samples|BorderWidth)"
    r"|redActionFace|normalFace|destructive|trackLabelGlowLocally)\s*:\s*(.*?)\s*$"
)
has("property bool useStandardActionFace: false")
found = color_or_glow.findall(CROSS)
assert sorted(k for k, _ in found) == sorted(allowed), found
for key, value in found:
    assert value == allowed[key], (key, value)
assert not re.search(r"(?m)^\s*destructive\s*:", CROSS), "Close is not destructive"
has("&& (normalFace || (washSafePerimeter && softGlowEnabled))")

assert not re.search(r"\b(?:root|window)\.close\(", CROSS)
for forbidden in ("MouseArea {", "DropShadow {", "RectangularShadow {"):
    assert forbidden not in CROSS, forbidden

print("CrossCloseButton source contracts: PASS")
