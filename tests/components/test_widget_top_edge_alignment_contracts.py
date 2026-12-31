#!/usr/bin/env python3
"""Verify the five requested control surfaces share FinanceW's visible top."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[2]

def source(path):
    return (root / path).read_text(encoding="utf-8")

hospital = source("widgets/HospitalW.qml")
social = source("widgets/messanger/MessagingW.qml")
notifications = source("widgets/notifications/NotificationsHubW.qml")
git = source("widgets/GitW.qml")
tasks = source("widgets/TasksW.qml")
time = source("widgets/TimeW.qml")
deck = source("widgets/MediaDeckW.qml")
weather = source("widgets/weather/WeatherStationW.qml")
finance = source("widgets/FinanceW.qml")
shell = source("shell.qml")

# These are compositor-relative QML coordinates, not a claim of live pixel
# measurements. The nominal top edges remain 9px when anchored to the output;
# Hi-Fi reserves its actual molded top-opener depth when larger.
assert "property int panelTopMargin: 0" in hospital
assert "property int topGlowGutter: 9" in hospital
assert "anchors.topMargin: root.frameInset" in hospital
assert "property int panelTopMargin: 0" in git
assert "property int topGlowGutter: 9" in git
assert git.count("anchors.topMargin: root.topGlowGutter") >= 2

assert "readonly property int glowGutter: 12" in tasks
assert "readonly property int frameTopInset: 9" in tasks
assert "TasksChassisPolicy.topMargin(" in tasks
assert "y: root.frameTopInset" in tasks
assert "anchors.topMargin: root.frameTopInset" in tasks
assert "implicitHeight: frameHeight + frameTopInset + bottomScreenGap" in tasks
assert "readonly property int frameHeight: chassisFrame.height" in tasks

assert "readonly property int glowGutter: 12" in time
assert "readonly property int frameTopInset: 9" in time
assert "defaultOrigin:Qt.point((timew.screen?.width??2560)-timew.implicitWidth-13,0)" in time
assert "y: timew.frameTopInset" in time
assert "anchors.topMargin: timew.frameTopInset" in time
assert "implicitHeight: frameHeight + frameTopInset + glowGutter" in time
assert "{ width: 432, height: 790 }" in time

assert "property int panelTopMargin: 9" in deck
# The Wayland surface starts above the visible chassis to draw its shadow and
# fully exposed molded opener. The subtract/add pair keeps the actual deck top
# at the effective requested position, and never clips the 10px opener.
assert "readonly property int closeTopTabDepth: 10" in deck
assert "readonly property int effectivePanelTop: Math.max(panelTopMargin, closeTopTabDepth)" in deck
assert "        top: effectivePanelTop - castTop" in deck
assert "readonly property int castTop: Math.max(closeTopTabDepth, Math.min(14, panelTopMargin))" in deck
for requested_top in (0, 9, 10, 14, 21, 140):
    effective_top = max(requested_top, 10)
    cast_top = max(10, min(14, requested_top))
    margin = effective_top - cast_top
    assert margin >= 0 and cast_top >= 10
    assert margin + cast_top == effective_top
    assert effective_top == max(requested_top, 10)
deck_frame = re.search(r"(?m)^    WindowPanelFrame \{\n(?P<body>[\s\S]*?)^    \}", deck)
assert deck_frame is not None
frame = deck_frame["body"]
assert re.search(r"(?m)^        id:\s*deckFrame\s*$", frame)
assert re.search(r"(?m)^        anchors\s*\{[^}]*top:\s*parent\.top(?:\s*[;}])", frame)
assert re.search(r"(?m)^        anchors\.topMargin:\s*deck\.castTop\s*$", frame)
assert re.search(r"(?m)^    property int panelHeight:\s*850 \+ extraScreenGap\s*$", deck)

# Weather Station still starts at its 1000x700 compact frame, with the same
# visible 9px top inset. Manual arrows now own its optional larger sizes.
weather_size = source("widgets/weather/StationChassisSizePolicy.js")
assert 'var levels = ["compact", "medium", "large", "fullscreen"]' in weather_size
assert ': mode === "medium" ? 1200 : 1000' in weather_size
assert ': mode === "medium" ? 850 : 700' in weather_size
assert "readonly property int chassisTopInset: 9" in weather
assert 'useDockAnchor:weatherStation.chassisLevel!=="fullscreen"' in weather
assert "top: placement.top" in weather
assert "right: Math.max(0,viewportWidth-implicitWidth-placement.left)" in weather
# Physical connector collars reserve both exterior gutters. The frame width
# must subtract the same gutters added to the surface, and its top and mask
# remain independent of the extra horizontal space.
assert "readonly property int rcaRightGutter: Math.max(8,50 - chassisRightMargin)" in weather
assert "implicitWidth: menuOpen ? frameWidth + socketLeftGutter + rcaRightGutter : 0" in weather
assert "viewportWidth - chassisRightMargin - socketLeftGutter - rcaRightGutter" in weather
frame = weather.split("id: stationBackground", 1)[1].split("// Full chassis fill", 1)[0]
assert "width: weatherStation.frameWidth" in frame
assert "height: weatherStation.frameHeight" in frame
assert "anchors.right: parent.right" in frame
assert "anchors.rightMargin: weatherStation.rcaRightGutter" in frame
assert "anchors.bottom: parent.bottom" in frame
assert "visible: weatherStation.menuOpen" in frame
assert "mask: Region {\n        x: stationBackground.x" in weather
assert "implicitHeight: menuOpen ? frameHeight : 0" in weather
assert "width: weatherStation.menuOpen ? weatherStation.frameWidth : 0" in weather
assert "height: weatherStation.menuOpen ? weatherStation.frameHeight : 0" in weather

# Compact retains the 790px TASKS and TimeW visible heights on large outputs.
# Expanded/Large grow without losing the common 9px visible top inset.
policy = source("widgets/FinanceChassisPolicy.js")
tasks_policy = source("widgets/TasksChassisPolicy.js")
assert 'mode === "compact" || mode === "expanded" ? 790' in policy
assert 'mode === "tall" ? 1020 : 1345' in policy
assert 'mode === "large" ? 1345 : mode === "expanded" ? 1020 : 790' in tasks_policy
assert 'var position = Number(chassisTopY) - Number(gutter);' in tasks_policy
assert 'readonly property int frameHeight: Math.min(' in time

# Finance uses one 9px visible top line through all five chassis levels.
assert "readonly property int frameTopInset: 9" in finance
assert "readonly property int bottomScreenGap: 8" in finance
assert "compactTopLift" not in finance
assert "anchors.topMargin: root.frameTopInset" in finance
assert "panelTopMargin: 0" in hospital
assert "chassisTopY: hospitalWindow.panelTopMargin" in shell
assert "+ hospitalWindow.topGlowGutter" in shell

# This is a *visible frame* alignment, not a comparison of QsWindow heights.
# Notifications draws its WindowPanelFrame with 8px on BOTH edges; its
# PanelWindow has top/bottom anchors and a 5px screen-bottom margin.
assert "property int panelBottomMargin: 5" in notifications
assert "property int frameInset: 8" in notifications
assert "anchors.fill: parent\n            anchors.margins: root.frameInset" in notifications
assert "        bottom: true" in notifications
assert "        top: true" in notifications
assert "        bottom: root.panelBottomMargin" in notifications

# Hospital must use the identical vertical anchor mode/margins and frame
# inset; screen.height is not equivalent to the compositor-owned QsWindow
# height when panels reserve work area above the actual viewport.
assert "property var notificationsReference: null" in hospital
assert "notificationsReference.panelBottomMargin : 5" in hospital
assert "property int panelHeight: Math.max(1, height - frameInset * 2)" in hospital
assert "implicitHeight: panelHeight" not in hospital
assert "        bottom: notificationBottomGap" in hospital
assert "anchors.topMargin: root.frameInset" in hospital
assert "property int frameInset: 8" in hospital

# Social is a separate Sway FloatingWindow. The shared social window and
# Discord/X follower geometry are sized from the visible notification panel.
assert "property var notificationsReference: null" in social
assert "notificationsReference.frameInset : 8" in social
assert "notificationsReference.panelBottomMargin : 5" in social
assert "Math.round(notificationsReference.height) - 2 * notificationsFrameInset" in social
assert "property int sharedPanelHeight: defaultPanelHeight" in social
assert "height: messagingWindow.sharedPanelHeight" in social
# Sway's get_workspaces rect already begins below the reserved bar/gap.
# Previous QScreen.geometry.y (physical top) positioned Social behind it.
# The corrected opening Y is only the *workarea top*, with no second inset.
assert "readonly property int defaultPanelY: Math.round(swayAreaY)" in social
assert 'messagingWindow.swayAreaY = workspace.rect.y;' in social
assert 'messagingWindow.swayGeometryReady = true;' in social
assert "if (!swayGeometryReady || sharedPositionReady)" in social
assert "sharedPanelY = Math.round(defaultPanelY);" in social
assert "(screen ? screen.geometry.y : 0)" not in social
assert "swayAreaY + swayAreaHeight - defaultPanelHeight" not in social
# Operator requested another +7px after merged PR #828's +7px:
# Social's DEFAULT X is now +14px relative to its original position.
# Preserve the 1210px width, existing margin and Sway/Discord following.
assert "readonly property int defaultPanelX: swayAreaX + swayAreaWidth - margins.right - defaultPanelWidth + 14" in social
assert "        right: 10" in social
assert "property int defaultPanelWidth: 1210" in social
assert "sharedPanelX = Math.round(defaultPanelX);" in social
assert "readonly property int discordX: sharedPanelX + appSelectorWidth + discordGap + discordInset" in social
for workspace_x, workspace_width in ((0, 2560), (2573, 1360), (-1920, 1920)):
    original_x = workspace_x + workspace_width - 10 - 1210
    previous_x = original_x + 7
    new_x = original_x + 14
    assert new_x - previous_x == 7
    assert new_x - original_x == 14
    # This is 4px past the workarea's right edge by operator request.
    # Sway may independently constrain visible placement at runtime.
    assert workspace_x + workspace_width - (new_x + 1210) == -4
assert "property int defaultPanelHeight: Math.max(" in social
# Runtime geometry may diverge after the user resizes Social or any verified
# external app. Defaults are first-runtime initialization only; reopening the
# menu must not overwrite the canonical shared rectangle.
menu_open = social.split("onMenuOpenChanged: {", 1)[1]
assert "sharedPanelWidth = defaultPanelWidth;" not in menu_open
assert "sharedPanelHeight = defaultPanelHeight;" not in menu_open
assert "property int sharedPanelWidth: defaultPanelWidth" in social
assert "property int sharedPanelHeight: defaultPanelHeight" in social
assert "const" not in social.split("readonly property int defaultPanelY:", 1)[1].split("readonly property int discordX:", 1)[0]
assert "notificationsReference: notificationsHubWindow" in shell
# Social and Hospital retain their original visible-height reference;
# Apollo, Git and CPU++ now use the resolved Notifications window height.
assert shell.count("notificationsReference: notificationsHubWindow") == 5

# Geometry arithmetic. All three visible frames use identical 8px insets
# and lower screen clearance. The Sway floating position is a separately
# reviewed initial-placement estimate, not proof of compositor placement.
for window_height in (763, 1075, 1435, 1595):
    notification_frame = window_height - 16
    hospital_frame = window_height - 16
    social_frame = window_height - 16
    assert notification_frame == hospital_frame == social_frame
    assert 8 + hospital_frame + 8 == window_height

# Initial Social placement uses the absolute Sway workarea top as provided.
# Changing monitor placement or the bar's reserved inset changes only Y.
for workarea_y in (-1080, 0, 42, 82, 1440):
    initial_y = round(workarea_y)
    assert initial_y == workarea_y

# Hospital retains its 744px original width, now as the default for a
# horizontally stepped, screen-clamped chassis. Vertical top/bottom geometry
# and the other widgets' geometry remain independent of those width steps.
hospital_width = source("services/hospital/HospitalHorizontalChassisPolicy.js")
assert "property int panelWidthTick: 0" in hospital
assert "readonly property int panelWidth: CustomSize.frameAt(panelWidthTick, widthKnots).width" in hospital
assert "const HOSPITAL_WIDTH_STEPS = [744, 984, 1224, 1464]" in hospital_width
assert "anchors.topMargin: root.frameInset" in hospital
assert "height: root.panelHeight" in hospital
assert "property int defaultPanelWidth: 1210" in social
assert "{ width: 1120, height: 790 }" in git
assert "readonly property int panelHeight: sizeTick === 100 ? heightBudget : normalSize.height" in git
assert "visible: true" in hospital and "visible: true" in git
assert "visible: true" in tasks and "visible: true" in time
assert "visible: menuOpen" in deck
assert "WlrLayershell.layer: WlrLayer.Overlay" in deck

print("Visible Notification/Social/Hospital frame-size alignment + top-edge contracts: PASS")
