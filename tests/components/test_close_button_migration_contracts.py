#!/usr/bin/env python3
"""Cross-widget close × migration: visual reuse without changing close authority."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
CLOSE = (ROOT / "components/CloseButton.qml").read_text(encoding="utf-8")
cases = {
    "widgets/CompanyHubEditor.qml": ("CrossCloseButton {", "onCloseRequested: editor.cancelRequested()"),
    "widgets/TimeResyncPopup.qml": ("CrossCloseButton {", "onCloseRequested: popup.closeRequested()"),
    "widgets/GitHubProjectsFieldEditor.qml": ("Components.CrossCloseButton {", "onCloseRequested: root.closeEditor()"),
}
for path, (component, handler) in cases.items():
    source = (ROOT / path).read_text(encoding="utf-8")
    expected = 1
    assert source.count(component) == expected, (path, "reviewed CrossCloseButton count")
    assert handler in source, (path, "original close behavior")
    if path == "widgets/CameraW.qml":
        assert 'label: DaggerGlyph.cross' not in source

# Preserve distinct semantics and sizing of special-case close surfaces.
company_editor = (ROOT / "widgets/CompanyHubEditor.qml").read_text(encoding="utf-8")
assert "available: !editor.saving" in company_editor
popup = (ROOT / "widgets/TimeResyncPopup.qml").read_text(encoding="utf-8")
assert 'width: 25' in popup
trash = (ROOT / "modules/Trash.qml").read_text(encoding="utf-8")
assert "managed: true" in trash
assert "onManagedCloseRequested: trashLauncher.toggle()" in trash
assert "CrossCloseButton {" not in trash
assert "managedHeaderExtras: Component {" in trash
assert "id: trashLiveIndicator" in trash
camera = (ROOT / "widgets/CameraW.qml").read_text(encoding="utf-8")
assert "managed: true" in camera
assert "onManagedCloseRequested: camera.menuOpen = false" in camera
assert "CrossCloseButton {" not in camera
assert 'label: "X"' not in camera
cpu = (ROOT / "widgets/CpuPlusW.qml").read_text(encoding="utf-8")
assert "id: cpuPlusCloseMouse" not in cpu

# Notification stored card Burn is one-item deletion, while header × only
# closes the history window. CLEAR ALL remains a separate destructive action.
notifications = (ROOT / "widgets/notifications/NotificationsHubW.qml").read_text(encoding="utf-8")
assert 'label: "CLEAR ALL"' in notifications
assert "root.requestClearAllForApp(notificationEntry.appKey, notificationEntry.source)" in notifications
assert "BurnButton {" in notifications
assert "burnTargetKey:JSON.stringify([notificationEntry.notificationId,notificationEntry.eventRevision])" in notifications
assert "onBurnCommitRequested:(key,token)=>" in notifications
assert "root.dismissNotification(exact[0],exact[1])" in notifications
assert "notificationBurn.finishBurn(key,token,ok" in notifications
assert "id: notificationChrome" in notifications
assert "onManagedCloseRequested: root.close()" in notifications

# An Identity Center X intentionally removes a specific identity: not a Close.
identity = (ROOT / "widgets/cpuplus/CpuPlusIdManagementPane.qml").read_text(encoding="utf-8")
remove = identity.split("id: removeButton", 1)[1].split("Column {", 1)[0]
assert "label: DaggerGlyph.cross" in remove and "destructive: true" in remove
assert 'Accessible.name: "Remove local ID"' in remove
assert "pane.identities.length > 1" in remove and "pane.snapshot.writable" in remove
assert "onClicked: pane.armRemove(idRow.modelData.id," in remove
assert "item.id === pane.removeArmedId && item.name === pane.removeArmedName" in identity
assert "SocialIdentityStore.removeIdentity(removeArmedId)" in identity

# Callers now render CrossCloseButton (one-line glyph rollback in its label).
# CloseButton retains its ordinary × rollback identity and now uses the
# canonical sampled glyph hash plus independent semantic Prism rim.
for key in (
    'label: "×"', "height: width * 16 / 17",
    "hoverFillColor: Colors.yellow", "hoverForegroundColor: Colors.red",
    "pressedFillColor: Colors.magenta", "pressedForegroundColor: Colors.black",
    "contentGlowPressedOpacity: 1.0",
    "contentGlowIdleOpacity: VisualLanguage.textHashOpacity",
    "softGlowEnabled: false", "wideGlowEnabled: false",
    "perimeterGlowEnabled: false", 'objectName: "closePrismRim"',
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

# DW5a uses the canonical frame's single shared header instead of duplicating controls.
tomograph = (ROOT / "widgets/TomographW.qml").read_text(encoding="utf-8")
chrome = (ROOT / "components/WidgetChrome.qml").read_text(encoding="utf-8")
assert "managed: true" in tomograph and "managedBodyItem: tomographBody" in tomograph
assert "onManagedCloseRequested: root.requestClose(true)" in tomograph
assert tomograph.count("PanelWindow {") == 1
assert "CrossCloseButton {" not in tomograph and "ResizeCubeButton {" not in tomograph
assert chrome.count("CrossCloseButton {") == 1 and chrome.count("ResizeCubeButton {") == 1
legacy_size = re.search(r'function legacySize\(level\)\s*\{([\s\S]*?)\n\s*\}', tomograph)
assert legacy_size, "Tomograph's legacy size policy is missing"
assert 'width: level === "compact" ? 560 : level === "expanded" ? 800 : viewportWidth' in legacy_size[1]
assert 'height: level === "compact" ? 460 : level === "expanded" ? 720 : viewportHeight' in legacy_size[1]
assert 'requestedFrame: customSizeTick < 0 ? legacySize(chassisLevel)' in tomograph
assert 'implicitWidth: Math.max(1, Math.min(targetWidth, screen ? viewportWidth - 30 : 560))' in tomograph
assert 'implicitHeight: Math.max(1, Math.min(targetHeight, screen ? viewportHeight - 165 : 460))' in tomograph

# DW5b: Cherry inherits the same close and resize controls and preserves its dock.
cherry = (ROOT / "modules/HyperVoice.qml").read_text(encoding="utf-8")
assert "managed: true" in cherry and "managedBodyItem: cherryBody" in cherry
assert "onManagedCloseRequested: root.requestClose(true)" in cherry
assert cherry.count("PanelWindow {") == 2
assert "CrossCloseButton {" not in cherry and "ResizeCubeButton {" not in cherry
assert 'level === "compact" ? 562' in cherry
assert 'level === "compact" ? 440' in cherry
assert "onManagedResizeProgressRequested: tick => root.requestSizeTick(tick)" in cherry
assert 'label: "×"' not in cherry

company = (ROOT / "widgets/CompanyNetworkW.qml").read_text(encoding="utf-8")
assert "managed: true" in company
assert "onManagedCloseRequested: root.menuOpen = false" in company
assert "CrossCloseButton {" not in company
assert "managedHeaderIdentity: Component {" in company
assert "managedHeaderExtras: Component {" in company

finance = (ROOT / "widgets/FinanceW.qml").read_text(encoding="utf-8")
assert "managed: true" in finance
assert "onManagedCloseRequested: root.menuOpen = false" in finance
assert "CrossCloseButton {" not in finance

tasks = (ROOT / "widgets/TasksW.qml").read_text(encoding="utf-8")
assert "managed: true" in tasks
assert "onManagedCloseRequested: root.menuOpen = false" in tasks
assert "CrossCloseButton {" not in tasks

git = (ROOT / "widgets/GitW.qml").read_text(encoding="utf-8")
assert "managed: true" in git
assert ('onManagedCloseRequested: {\n'
        '                root.traceGitClose("close-activation-dispatched");\n'
        '                root.close();\n'
        '            }') in git
assert "SharedComponents.CrossCloseButton {" not in git

hospital = (ROOT / "widgets/HospitalW.qml").read_text(encoding="utf-8")
assert "managed: true" in hospital
assert "onManagedCloseRequested: root.close()" in hospital
assert "CrossCloseButton {" not in hospital

apollo = (ROOT / "widgets/ApolloHubW.qml").read_text(encoding="utf-8")
assert "managed: true" in apollo
assert "onManagedCloseRequested: hub.menuOpen = false" in apollo
assert "CrossCloseButton {" not in apollo
assert "if (!hubChrome.dismissMenus())" in apollo

timew = (ROOT / "widgets/TimeW.qml").read_text(encoding="utf-8")
assert "managed: true" in timew
assert "onManagedCloseRequested: timew.menuOpen = false" in timew
assert "CrossCloseButton {" not in timew
assert "else if (!timewFrame.dismissMenus())" in timew

weather = (ROOT / "widgets/weather/WeatherStationW.qml").read_text(encoding="utf-8")
assert "managed: true" in weather
assert "CrossCloseButton {" not in weather
assert "onManagedCloseRequested: weatherStation.close()" in weather
assert 'managedCloseAccessibleName: "Close Weather Station"' in weather

assert "managed: true" in cpu
assert "CrossCloseButton {" not in cpu
assert "onManagedCloseRequested: cpuPlusWindow.close()" in cpu
