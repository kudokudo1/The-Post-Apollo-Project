#!/usr/bin/env python3
"""TASKS minimal mapped menu: stable geometry, safe closed input, real close."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MENU = (ROOT / "widgets/TasksW.qml").read_text(encoding="utf-8")
CLOSE = (ROOT / "components/CloseButton.qml").read_text(encoding="utf-8")
SHELL = (ROOT / "shell.qml").read_text(encoding="utf-8")

# Reuse actual FinanceW/TimeW chassis geometry; dock width remains independent.
assert "PanelWindow {" in MENU
assert 'import "Quickshell"' not in MENU  # built-in imports, not string imports
assert 'import "../components"' in MENU
assert 'import "TasksChassisPolicy.js" as TasksChassisPolicy' in MENU
assert 'property int resizeTick: 0' in MENU
assert "readonly property var chassisFrame: CustomSize.frameAt(resizeTick, resizeKnots)" in MENU
assert "TasksChassisPolicy.frame(" in MENU
assert "readonly property int frameWidth: chassisFrame.width" in MENU
assert "readonly property int frameHeight: chassisFrame.height" in MENU
assert "readonly property int glowGutter: 12" in MENU
assert "readonly property int frameTopInset: 9" in MENU
assert "readonly property int bottomScreenGap: 12" in MENU
assert "implicitWidth: frameWidth + glowGutter * 2" in MENU
assert "implicitHeight: frameHeight + frameTopInset + bottomScreenGap" in MENU
assert "y: root.frameTopInset" in MENU
assert "anchors.topMargin: root.frameTopInset" in MENU
assert "TasksChassisPolicy.leftMargin(" in MENU
assert "TasksChassisPolicy.topMargin(" in MENU
assert "root.implicitWidth)" in MENU
assert "root.implicitHeight, root.glowGutter)" in MENU
assert "function requestChassisTick(tick)" in MENU
assert "resizeTick = tick;" in MENU
assert '["compact", "expanded", "tall", "large"]' in MENU
# Shared Tesseract owns gestures and forwards only valid owner size intents.
CHROME = (ROOT / "components/WidgetChrome.qml").read_text(encoding="utf-8")
FRAME = (ROOT / "components/WindowPanelFrame.qml").read_text(encoding="utf-8")
assert "managed: true" in MENU
assert MENU.count("ResizeButton {") == 0
assert MENU.count("ResizeCubeButton {") == 0
assert CHROME.count("ResizeCubeButton {") == 1
# Standard Tasks chrome retains resize management; a separate tray host
# may opt into local popup actions instead of dispatching owner resize.
assert "property Item managedContextControlsHost: null" in FRAME
assert "contextualControlsHost: panelFrame.managedContextControlsHost" in FRAME
assert "managedContextControlsHost:" not in MENU
assert "readonly property bool useLocalTrayTools: contextualControlsHost?.localPopupActions === true" in CHROME
CUBE = CHROME.split("ResizeCubeButton {", 1)[1].split("CrossCloseButton {", 1)[0]
assert "managementEnabled: !root.useLocalTrayTools" in CUBE
assert "onResizeStepRequested: delta => { if (!root.useLocalTrayTools) root.stepSize(delta); }" in CUBE
assert 'onLeftClicked: if (root.useLocalTrayTools) root.activateTrayTool("tesseract")' in CUBE
assert "next !== sizeIndex && requestSize(sizeOptions[next].id)" in CHROME
assert "onSizeRequested: level => panelFrame.managedSizeRequested(level)" in FRAME
assert "sizeOptions: root.managedSizeIds.map" in MENU
assert "onManagedSizeRequested: level => root.requestChassisLevel(level)" in MENU
assert "onManagedResizeProgressRequested: tick => root.requestChassisTick(tick)" in MENU
assert "!CustomSize.validTick(tick) || tick === resizeTick" in MENU
assert "managedHeaderExtras: Component {" in MENU
assert "id: feedBadge" in MENU
assert "id: notesSaveProgress" in MENU
assert 'root.notesStoreState === "saving"' in MENU
assert 'caption: "SAVING"' in MENU
assert "managedBodyItem: tasksBody" in MENU
assert "parent: tasksFrame.managedBodyHost" in MENU
assert 'root.editorHeightLimit' in MENU
assert '[350, 480, 560, 640]' in MENU
assert "mainModeContent.height * 0.55" in MENU
# The size changes must not reconstruct the Tasks page or shared store.
assert MENU.count("PanelWindow {") == 1
assert MENU.count("ApolloHubTodoMini {") == 1
assert MENU.count("TaskDetailsPane {") == 1
resize_code = MENU[MENU.index("function requestChassisTick(tick)"):MENU.index("function toggle()")]
for forbidden in ("menuOpen =", "selectedMainModeIndex =", "refresh()", "addTask(", "saveDetails("):
    assert forbidden not in resize_code, forbidden

# Leave the Wayland surface mapped and empty its pointer mask when closed.
assert "WlrLayershell.layer: WlrLayer.Overlay" in MENU
assert "WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None" in MENU
assert "focusable: root.menuOpen" in MENU
assert "visible: true" in MENU
assert "mask: Region {" in MENU
assert "width: root.menuOpen ? root.frameWidth : 0" in MENU
assert "height: root.menuOpen ? root.frameHeight : 0" in MENU
assert "visible: root.menuOpen" in MENU
assert "menuOpen = !menuOpen;" in MENU
assert "CloseButton {" not in MENU
assert CHROME.count("CrossCloseButton {") == 1
assert "onManagedCloseRequested: root.menuOpen = false" in MENU
assert "onMenuOpenChanged: {" in MENU
assert "tasksFrame.forceActiveFocus();" in MENU
assert "focus: root.menuOpen" in MENU
assert "Keys.onEscapePressed: function(event)" in MENU
assert "if (!tasksFrame.dismissMenus()) root.menuOpen = false;" in MENU
assert "event.accepted = true;" in MENU
assert "Qt.WindowShortcut" not in MENU  # Preserve child text-input Escape handling.


# Standard chrome and truthful empty state; avoid invented task data.
assert "WindowPanelFrame {" in MENU
assert "fillColor: Colors.black" in MENU
assert "borderColor: Colors.cyan" in MENU
assert "glowColor: Colors.cyan" in MENU
assert 'widgetHeading: "TASKS // " + root.activeMode.label' in MENU
assert "managedHeadingColor: Colors.magenta" in MENU
assert "managedDividerColor: Colors.cyan" in MENU
# The header now inherits its canonical × and non-destructive red state
# from the universal CloseButton, not from duplicated TasksW properties.
assert "CloseButton {" not in MENU
assert CHROME.count("CrossCloseButton {") == 1
assert "onManagedCloseRequested: root.menuOpen = false" in MENU
assert 'label: "×"' in CLOSE
assert "destructive: false" in CLOSE
assert "accentColor: Colors.red" in CLOSE
assert "hoverForegroundColor: Colors.red" in CLOSE
assert "pressedForegroundColor: Colors.black" in CLOSE
assert "contentGlowPressedOpacity: 1.0" in CLOSE
assert "softGlowPressedOpacity: 1.0" in CLOSE
assert "wideGlowPressedOpacity: 1.0" in CLOSE
assert "text: root.feedStatus" in MENU
assert 'emptyTitle: "NO TASKS LOADED"' in MENU
assert 'emptyDetail: "LOCAL CHECKLIST"' in MENU

# Five independent main modes, selected from one existing menu and
# rendered by ModeButton instead of five ad hoc click/halo implementations.
expected_modes = ("tasks", "today", "projects", "planner", "sync", "notes")
assert "readonly property var mainModes: [" in MENU
for mode_id in expected_modes:
    assert f'id: "{mode_id}"' in MENU
assert MENU.count("emptyTitle: ") == len(expected_modes)
assert MENU.count("emptyDetail: ") == len(expected_modes)
assert 'property int selectedMainModeIndex: 0' in MENU
assert "readonly property var activeMode: mainModes[selectedMainModeIndex]" in MENU
assert "function selectMainMode(index)" in MENU
assert "if (index >= 0 && index < mainModes.length)" in MENU
assert "selectedMainModeIndex = index;" in MENU
assert "id: mainModeRail" in MENU
assert "model: root.mainModes" in MENU
assert MENU.count("ModeButton {") == 1
assert "textOnly: true" in MENU
assert "bordered: false" in MENU
assert "selected: root.selectedMainModeIndex === index" in MENU
assert "onTriggered: root.selectMainMode(index)" in MENU
assert "text: root.activeMode.emptyTitle" in MENU
assert "text: root.activeMode.emptyDetail" in MENU
assert "anchors.left: mainModeRail.right" in MENU
assert "WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None" in MENU
assert "focusable: root.menuOpen" in MENU

for forbidden in (
    "Process {", "FileView {", "JsonAdapter {", "Timer {",
    "Qt.openUrlExternally", "fetch(", "running: true",
):
    assert forbidden not in MENU, forbidden

assert "TasksW {" in SHELL
print("TASKS basic menu contracts: PASS")
