#!/usr/bin/env python3
"""Cross-widget close × migration: visual reuse without changing close authority."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
CLOSE = (ROOT / "components/CloseButton.qml").read_text(encoding="utf-8")
cases = {
    "modules/HyperVoice.qml": ("CrossCloseButton {", "onCloseRequested: root.menuOpen = false"),
    "widgets/FinanceW.qml": ("CrossCloseButton {", "onCloseRequested: root.menuOpen = false"),
    "widgets/CameraW.qml": ("CrossCloseButton {", "onCloseRequested: camera.menuOpen = false"),
    "widgets/CompanyNetworkW.qml": ("CrossCloseButton {", "onCloseRequested: root.menuOpen = false"),
    "widgets/TasksW.qml": ("CrossCloseButton {", "onCloseRequested: root.menuOpen = false"),
    "widgets/CpuPlusW.qml": ("CrossCloseButton {", "onCloseRequested: cpuPlusWindow.close()"),
    "widgets/weather/WeatherStationW.qml": ("CrossCloseButton {", "onCloseRequested: weatherStation.close()"),
    "widgets/TimeW.qml": ("CrossCloseButton {", "onCloseRequested: timew.menuOpen = false"),
    "widgets/ApolloHubW.qml": ("CrossCloseButton {", "onCloseRequested: hub.menuOpen = false"),
    "widgets/GitW.qml": ("SharedComponents.CrossCloseButton {", "onCloseRequested: root.close()"),
    "widgets/HospitalW.qml": ("CrossCloseButton {", "onCloseRequested: root.close()"),
    "modules/Trash.qml": ("CrossCloseButton {", "onCloseRequested: trashLauncher.toggle()"),
    "widgets/CompanyHubEditor.qml": ("CrossCloseButton {", "onCloseRequested: editor.cancelRequested()"),
    "widgets/TimeResyncPopup.qml": ("CrossCloseButton {", "onCloseRequested: popup.closeRequested()"),
    "widgets/notifications/NotificationsHubW.qml": (
        "CrossCloseButton {", "root.dismissNotification(notificationEntry.notificationId)"),
    "widgets/GitHubProjectsFieldEditor.qml": ("Components.CrossCloseButton {", "onCloseRequested: root.closeEditor()"),
}
for path, (component, handler) in cases.items():
    source = (ROOT / path).read_text(encoding="utf-8")
    expected = 2 if path == "widgets/notifications/NotificationsHubW.qml" else 1
    assert source.count(component) == expected, (path, "reviewed CrossCloseButton count")
    assert handler in source, (path, "original close behavior")
    if path == "widgets/CameraW.qml":
        assert 'label: "X"' not in source

# Preserve distinct semantics and sizing of special-case close surfaces.
company_editor = (ROOT / "widgets/CompanyHubEditor.qml").read_text(encoding="utf-8")
assert "available: !editor.saving" in company_editor
popup = (ROOT / "widgets/TimeResyncPopup.qml").read_text(encoding="utf-8")
assert 'width: 25' in popup
trash = (ROOT / "modules/Trash.qml").read_text(encoding="utf-8")
assert "id: closeTrashButton" in trash and "width: 30" in trash
# ReloadButton joins the same header row without displacing the Close ×.
# The title width follows actual siblings instead of a stale fixed deduction.
assert "id: trashHeaderRow" in trash
assert "- trashResizeCube.width\n" in trash  # one Tesseract replaced the pair
assert "trashLiveIndicator.width - trashHeaderReloadButton.width" in trash
assert "closeTrashButton.width - trashHeaderRow.spacing * 4" in trash
camera = (ROOT / "widgets/CameraW.qml").read_text(encoding="utf-8")
assert "cameraCloseButton.width" in camera
assert 'label: "X"' not in camera
cpu = (ROOT / "widgets/CpuPlusW.qml").read_text(encoding="utf-8")
assert "id: cpuPlusCloseMouse" not in cpu

# Notification card × is one-item dismiss, while the new header × only
# closes the history window. CLEAR ALL remains a separate destructive action.
notifications = (ROOT / "widgets/notifications/NotificationsHubW.qml").read_text(encoding="utf-8")
assert 'label: "CLEAR ALL"' in notifications
assert "root.requestClearAllForApp(notificationEntry.appKey, notificationEntry.source)" in notifications
assert "onCloseRequested:" in notifications
assert "root.dismissNotification(notificationEntry.notificationId)" in notifications
assert "id: closeNotificationsHubButton" in notifications
assert "onCloseRequested: root.close()" in notifications

# An Identity Center X intentionally removes a specific identity: not a Close.
identity = (ROOT / "widgets/cpuplus/CpuPlusIdManagementPane.qml").read_text(encoding="utf-8")
assert "id: removeButton" in identity and 'label: "X"' in identity

# Callers now render CrossCloseButton (one-line glyph rollback in its label).
# CloseButton stays untouched as the full rollback target: revert the
# migration commit to restore it. Its visual identity is still pinned here.
for key in (
    'label: "×"', "height: width * 16 / 17",
    "hoverFillColor: Colors.yellow", "hoverForegroundColor: Colors.red",
    "pressedFillColor: Colors.red", "pressedForegroundColor: Colors.black",
    "contentGlowPressedOpacity: 1.0",
    "softGlowPressedOpacity: 1.0",
    "wideGlowPressedOpacity: 1.0",
    "trackLabelGlowLocally: true",
    "onLeftClicked: closeButton.closeRequested()",
):
    assert key in CLOSE, key

# A repository-wide inventory catches other literal X/× glyph users without
# reclassifying destructive Remove actions as ordinary Close automatically.
# A nonempty inventory is a review queue, not permission for mass conversion.
remaining = []
for scope in ("widgets", "modules"):
    for path in sorted((ROOT / scope).rglob("*.qml")):
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if re.search(r'\b(?:label|text):\s*["\'](?:X|×)["\']', line):
                remaining.append(f"{path.relative_to(ROOT)}:{lineno}: {line.strip()}")
print("Residual literal X/× control inventory:")
for record in remaining:
    print("  " + record)

print("CloseButton cross-widget migration contracts: PASS")

# These two header exits inherit the shared glyph and red recipe without overrides.
for path, name in (("modules/HyperVoice.qml", "Cherry"),):
    source = (ROOT / path).read_text(encoding="utf-8")
    block = re.search(r"(?<!\w)CrossCloseButton\s*\{([^}]+)\}", source).group(1)
    assert f'Accessible.name: "Close {name}"' in block
    assert "onCloseRequested: root.menuOpen = false" in block
    assert not re.search(r"(?m)^\s*(?:label\w*|\w*Color|destructive|redActionFace)\s*:", block)
    assert not re.search(r'(?m)^\s*CloseButton\s*\{', source)
assert 'label: "×"' not in (ROOT / "modules/HyperVoice.qml").read_text(encoding="utf-8")

# Tesseract resizes the same corner-anchored surface; the exit stays separate.
for path, cube, close, compact_w, compact_h in (
    ("modules/HyperVoice.qml", "cherryResizeCube", "cherryCloseButton", 562, 440),
):
    source = (ROOT / path).read_text(encoding="utf-8")
    assert source.count("ResizeCubeButton {") == 1
    assert source.index("id: " + cube) < source.index("id: " + close)
    assert "managementEnabled: true" in source
    assert 'property string chassisLevel: "compact"' in source
    assert "ChassisPolicy.step(chassisLevel, delta)" in source
    assert '(delta > 0 && canGrow) || (delta < 0 && canShrink)' in source
    assert f'chassisLevel === "compact" ? {compact_w}' in source
    assert f'chassisLevel === "compact" ? {compact_h}' in source
    assert cube + ".width - " + close + ".width - 2 * parent.spacing" in source
    assert source.count("PanelWindow {") == 1

# DW5a uses the canonical frame's single shared header instead of duplicating controls.
tomograph = (ROOT / "widgets/TomographW.qml").read_text(encoding="utf-8")
chrome = (ROOT / "components/WidgetChrome.qml").read_text(encoding="utf-8")
assert "managed: true" in tomograph and "managedBodyItem: tomographBody" in tomograph
assert "onManagedCloseRequested: root.menuOpen = false" in tomograph
assert tomograph.count("PanelWindow {") == 1
assert "CrossCloseButton {" not in tomograph and "ResizeCubeButton {" not in tomograph
assert chrome.count("CrossCloseButton {") == 1 and chrome.count("ResizeCubeButton {") == 1
assert 'chassisLevel === "compact" ? 420' in tomograph
assert 'chassisLevel === "compact" ? 360' in tomograph
