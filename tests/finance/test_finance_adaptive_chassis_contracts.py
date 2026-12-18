#!/usr/bin/env python3
"""M0 guarded window resizing and in-workspace tools source contracts."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[2]
menu = (root / "widgets/FinanceW.qml").read_text(encoding="utf-8")
policy = (root / "widgets/FinanceChassisPolicy.js").read_text(encoding="utf-8")
host = (root / "widgets/FinanceToolHost.qml").read_text(encoding="utf-8")
git = (root / "widgets/GitW.qml").read_text(encoding="utf-8")

assert 'import "FinanceChassisPolicy.js" as FinanceChassisPolicy' in menu
assert 'property string chassisLevel: "compact"' in menu
assert 'return FinanceChassisPolicy.frame(' in menu
assert 'readonly property var sizeTicks: [0, 25, 50, 75, 100]' in menu
assert 'ResizeCurve.sample(customSizeTick, sizeStops)' in menu
assert 'tesseractResizeProgress: root.sizeTick' in menu
assert 'onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)' in menu
assert 'return requestChassisLevel(FinanceChassisPolicy.financeLevels[index])' in menu
assert 'readonly property int frameWidth: chassisFrame.width' in menu
assert 'readonly property int frameHeight: chassisFrame.height' in menu
# All five FinanceW levels share the Git/Hospital 9px visible top line;
# the 8px bottom reserve is part of the actual mapped window's height.
# Git retains the same 790px height at its default (middle) tier,
# but now permits a deliberately operator-selected fullscreen fourth tier.
assert '{ width: 1120, height: 790 }' in git
assert 'readonly property int panelHeight: sizeTick === 100 ? heightBudget : normalSize.height' in git
assert 'property int topGlowGutter: 9' in git
assert 'var financeLevels = ["compact", "expanded", "tall", "large", "fullscreen"]' in policy
assert 'var levels = ["compact", "expanded", "fullscreen"]' in policy
assert 'var targetWidth = mode === "fullscreen" ? width' in policy
assert 'mode === "compact" ? 432 : 1000' in policy
assert 'mode === "compact" || mode === "expanded" ? 790' in policy
assert 'mode === "tall" ? 1020 : 1345' in policy
# Finance Large retains the separately approved 1345px height cap.
# Social now follows the *visible* Notifications frame, not the screen
# dimensions. Neither changes FinanceW's own geometry policy.
social = (root / "widgets/messanger/MessagingW.qml").read_text(encoding="utf-8")
assert 'property int defaultPanelHeight: Math.max(' in social
assert 'Math.round(notificationsReference.height) - 2 * notificationsFrameInset' in social
assert 'width: Math.min(width, targetWidth)' in policy
assert 'height: Math.min(height, targetHeight)' in policy
assert 'readonly property int frameTopInset: 9' in menu
assert 'readonly property int bottomScreenGap: 8' in menu
assert 'frameTopInset, bottomScreenGap, "finance"' in menu
assert 'compactTopLift' not in menu
assert 'chassisLevel === "compact" ? glowGutter' not in menu
assert 'implicitHeight: frameHeight + frameTopInset + bottomScreenGap' in menu
assert 'y: root.frameTopInset' in menu
assert 'anchors.topMargin: root.frameTopInset' in menu
assert 'anchors.bottomMargin: root.bottomScreenGap' in menu
assert 'FinanceChassisPolicy.topMargin(' in menu
assert 'FinanceChassisPolicy.leftMargin(' in menu
assert 'return requestSizeTick(sizeTicks.find(tick => tick > sizeTick));' in menu
assert 'return requestSizeTick(sizeTicks.slice().reverse().find(tick => tick < sizeTick));' in menu
assert 'managed: true' in menu
assert 'FinanceChassisPolicy.financeLevels.map' in menu
assert 'onManagedSizeRequested: level => root.requestChassisLevel(level)' in menu
assert 'FinanceChassisPolicy.financeLevels.indexOf(level) < 0' in menu
assert 'level === chassisLevel' in menu
assert 'chassisLevel = level;\n        customSizeTick = -1;\n        keyboardOwnershipRequested();' in menu
assert 'onLeftClicked: {' in menu

# Window object remains mapped; region and focus gate resize with the frame.
assert menu.count('PanelWindow {') == 1
assert 'visible: true' in menu
assert 'mask: Region {' in menu
assert 'width: root.menuOpen ? root.frameWidth : 0' in menu
assert 'height: root.menuOpen ? root.frameHeight : 0' in menu
assert 'WlrLayershell.layer: WlrLayer.Overlay' in menu
assert 'WlrKeyboardFocus.None' in menu
assert 'WlrKeyboardFocus.OnDemand' in menu
assert 'WlrKeyboardFocus.Exclusive' in menu
assert 'onMenuOpenChanged:' in menu
for function in ("expandChassis", "collapseChassis", "requestChassisLevel", "requestSizeTick"):
    # Scope to the resize handler itself. The unrelated open/close helpers
    # sit between requestChassisLevel and toggle and intentionally write menuOpen.
    resize = re.search(rf"^    function {function}\([^\n]*?\) \{{\n(.*?)^    \}}", menu, re.M | re.S)
    assert resize, function
    for dangerous in ('menuOpen =', 'clear()', 'refresh()', 'financeWrite.submit(',
                      'financeAllocationWrite.submit(', 'financeFundingWrite.submit('):
        assert dangerous not in resize.group(1), (function, dangerous)

# Reserved domains use a local tool slot. Its Loader is never controlled by
# window size or visibility: a resize cannot destroy the hosted instance.
assert menu.count('FinanceToolHost {') == 1
assert 'id: financeToolHost' in menu
assert 'visible: !actualBudgetPage.visible' in menu
assert 'property Component embeddedComponent: null' in host
assert 'active: host.toolConnected' in host
assert 'sourceComponent: host.embeddedComponent' in host
assert 'visible: host.toolConnected' in host
assert 'IN-WORKSPACE TOOL // NOT CONNECTED' in host
assert 'function frame(level, viewportWidth, viewportHeight, gutter, topInset, bottomGap, profile)' in policy
assert 'viewportPixels(viewportHeight, 768) - top - bottom' in policy
assert 'root.implicitHeight, root.frameTopInset)' in menu
assert 'function step(level, direction, profile)' in policy
for forbidden in ('Qt.openUrlExternally', 'Process {', 'openUrl(',
                  'exec(', 'financeWrite.submit(', 'financeFundingWrite.submit('):
    assert forbidden not in host, forbidden

print("FinanceW M0 adaptive chassis and internal host contracts: PASS")
