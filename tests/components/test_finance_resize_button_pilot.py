#!/usr/bin/env python3
"""Finance pilot: the Tesseract (formerly the resize arrows) preserves chassis ownership."""

from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[2]
finance = (root / "widgets/FinanceW.qml").read_text(encoding="utf-8")
shared = (root / "components/ResizeButton.qml").read_text(encoding="utf-8")

chrome = (root / "components/WidgetChrome.qml").read_text(encoding="utf-8")
frame = (root / "components/WindowPanelFrame.qml").read_text(encoding="utf-8")
assert "ResizeButton {" not in finance
assert "ResizeCubeButton {" not in finance
assert "managed: true" in finance
assert "FinanceChassisPolicy.financeLevels.map" in finance
assert "onManagedSizeRequested: level => root.requestChassisLevel(level)" in finance
assert "FinanceChassisPolicy.financeLevels.indexOf(level) < 0" in finance
assert "level === chassisLevel" in finance
assert "chassisLevel = level;\n        customSizeTick = -1;\n        keyboardOwnershipRequested();" in finance
assert chrome.count("ResizeCubeButton {") == 1
# Standard Finance retains the managed resize route. Local Control Tray
# pages own their physical gestures and must not resize the parent chassis.
assert "managedContextControlsHost:" not in finance
assert "property Item managedContextControlsHost: null" in frame
assert "contextualControlsHost: panelFrame.managedContextControlsHost" in frame
assert "useLocalTrayTools: contextualControlsHost?.localPopupActions === true" in chrome
assert "managementEnabled: !root.useLocalTrayTools" in chrome
step_handler = re.search(r"onResizeStepRequested: (delta => \{[^}]+\})", chrome)
assert step_handler
subprocess.run(["node", "-e", """
const assert = require("node:assert/strict");
const calls = [];
const root = {useLocalTrayTools: false, stepSize: delta => calls.push(delta)};
const dispatch = (""" + step_handler.group(1) + """);
dispatch(1); dispatch(-1);
assert.deepEqual(calls, [1, -1]);
root.useLocalTrayTools = true;
dispatch(1); dispatch(-1);
assert.deepEqual(calls, [1, -1], "tray gestures must not resize Finance");
"""], check=True)
assert "next !== sizeIndex && requestSize(sizeOptions[next].id)" in chrome
assert "onSizeRequested: level => panelFrame.managedSizeRequested(level)" in frame
assert "managedHeaderExtrasItem: financeHeaderExtras" in finance

# ResizeButton.qml is untouched: it remains the rollback target.
# The shared component only emits an intent; Finance still owns its policy.
assert "signal resizeRequested(int delta)" in shared
assert "height: width" in shared
assert "implicitWidth: 30" in shared
assert "labelPixelSize: 17" in shared
assert "property color decreaseAccentColor: Colors.orange" in shared
assert 'property color increaseAccentColor: "#A46AFF"' in shared
assert 'sizeTicks.find(tick => tick > sizeTick)' in finance
assert 'sizeTicks.slice().reverse().find(tick => tick < sizeTick)' in finance
assert "property string chassisLevel: \"compact\"" in finance
print("Finance Tesseract pilot contracts PASS")
