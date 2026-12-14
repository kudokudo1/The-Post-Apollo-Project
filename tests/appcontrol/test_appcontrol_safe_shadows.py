#!/usr/bin/env python3
"""Memory PR 2: AppControl's sourced Qt5Compat shadows are window-guarded.

Detaching shader-backed items crashes QtQuick in
QQuickShaderEffectSource::itemChange() on Qt 6.11. SafeDropShadow drops its
source once the sampled item leaves its window. This contract keeps
AppControlW free of raw sourced Qt5Compat effects and pins the layer.effect
shadows (a separate, still-open conversion) so new raw ones cannot appear.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
src = (ROOT / "widgets/AppControlW.qml").read_text()
lines = src.split("\n")

EFFECTS = ("DropShadow", "GaussianBlur", "FastBlur", "Glow", "RectangularGlow",
           "InnerShadow", "OpacityMask", "MaskedBlur", "RecursiveBlur",
           "ZoomBlur", "DirectionalBlur", "ThresholdMask", "Displace")

standalone = []
layer = []
for number, line in enumerate(lines, 1):
    for effect in EFFECTS:
        if re.match(r"^\s*" + effect + r"\s*\{", line):
            standalone.append((number, effect))
        if re.search(r"layer\.effect:\s*" + effect + r"\s*\{", line):
            layer.append((number, effect))

# No raw standalone (sourced) Qt5Compat effect remains.
assert standalone == [], standalone

# Every SafeDropShadow block uses safeSource and never sets source/visible.
safe = 0
for index, line in enumerate(lines):
    match = re.match(r"^(\s*)SafeDropShadow \{\s*$", line)
    if not match:
        continue
    safe += 1
    indent = len(match.group(1))
    body = []
    j = index + 1
    while not re.match(r"^\s{%d}\}" % indent, lines[j]):
        if len(lines[j]) - len(lines[j].lstrip()) == indent + 4:
            body.append(lines[j].strip())
        j += 1
    assert any(item.startswith("safeSource:") for item in body), index + 1
    assert not any(re.match(r"(source|visible)\s*:", item) for item in body), index + 1
assert safe == 54, safe

# layer.effect shadows are pinned until their conversion is decided.
counts = {}
for _, effect in layer:
    counts[effect] = counts.get(effect, 0) + 1
assert counts == {"DropShadow": 104, "GaussianBlur": 1}, counts

print("AppControl safe shadows: PASS (54 SafeDropShadow, 105 layer effects pinned)")
