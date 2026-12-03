#!/usr/bin/env python3
"""Finance pilot: the Tesseract (formerly the resize arrows) preserves chassis ownership."""

from pathlib import Path

root = Path(__file__).resolve().parents[2]
finance = (root / "widgets/FinanceW.qml").read_text(encoding="utf-8")
shared = (root / "components/ResizeButton.qml").read_text(encoding="utf-8")

header = finance.split("id: financeHeader", 1)[1].split("id: headerDivider", 1)[0]
assert header.count("ResizeButton {") == 0
assert header.count("ResizeCubeButton {") == 1
assert "ActionButton {" not in header

cube = header.split("id: financeResizeCube", 1)[1].split("id: financeFeedIndicator", 1)[0]
assert "managementEnabled: true" in cube
assert 'canShrink: root.chassisLevel !== "compact"' in cube
assert 'canGrow: root.chassisLevel !== "fullscreen"' in cube
assert "available: canShrink || canGrow" in cube
grow = cube.split("if (delta > 0 && canGrow) {", 1)[1].split("} else if", 1)[0]
shrink = cube.split("} else if (delta < 0 && canShrink) {", 1)[1]
for block, callback in ((grow, "root.expandChassis();"), (shrink, "root.collapseChassis();")):
    assert callback in block
    assert "root.keyboardOwnershipRequested();" in block
assert "onLeftClicked:" not in cube
assert "width:" not in cube and "height:" not in cube

# The Tesseract takes the old grow button's slot and gap; the diagnostics
# button keeps its own 7px gap, now to the cube.
assert "anchors.right: financeFeedIndicator.left" in cube
assert "anchors.rightMargin: 7" in cube
assert "anchors.verticalCenter: parent.verticalCenter" in cube
assert "anchors.right: financeResizeCube.left" in header

# ResizeButton.qml is untouched: it remains the rollback target.
# The shared component only emits an intent; Finance still owns its policy.
assert "signal resizeRequested(int delta)" in shared
assert "height: width" in shared
assert "implicitWidth: 30" in shared
assert "labelPixelSize: 17" in shared
assert "property color decreaseAccentColor: Colors.orange" in shared
assert 'property color increaseAccentColor: "#A46AFF"' in shared
assert 'FinanceChassisPolicy.step(chassisLevel, 1, "finance")' in finance
assert 'FinanceChassisPolicy.step(chassisLevel, -1, "finance")' in finance
assert "property string chassisLevel: \"compact\"" in finance
print("Finance Tesseract pilot contracts PASS")
