#!/usr/bin/env python3
"""Visual top/bottom alignment and operator header-selection contracts.

This is a source and arithmetic policy test, NOT native QML or the user's
running compositor. Test full-display geometry against the ACTUAL visible
Notifications/Social frame, not the untrimmed output height.
"""
from pathlib import Path
import re

ROOT=Path(__file__).resolve().parents[2]
def read(path):
    return (ROOT/path).read_text(encoding="utf-8")

apollo=read("widgets/ApolloHubW.qml")
git=read("widgets/GitW.qml")
cpu=read("widgets/CpuPlusW.qml")
time=read("widgets/TimeW.qml")
hub=read("widgets/notifications/NotificationsHubW.qml")
finance=read("widgets/FinanceW.qml")
shell=read("shell.qml")
shared=read("components/ResizeButton.qml")

# Operator-established Notifications visible bottom = screen - (5 + 8).
# On real machines both screenHeight and the frame gap are variables.
assert "property int panelBottomMargin: 5" in hub
assert "property int frameInset: 8" in hub
for path,source in (("apollo",apollo),("git",git),("cpu",cpu)):
    assert "property var notificationsReference: null" in source, path
    assert "notificationsReference.panelBottomMargin + notificationsReference.frameInset" in source, path
    assert "notificationsReference.height" in source, path
    assert "notificationsReference.panelTopMargin" in source, path
    assert "readonly property int visualBottomY:" in source, path
    assert "{ width: 99999, height: 99999 }" in source, path
    assert "property int sizeTick: 33" in source, path
    assert "readonly property int resizeLevel: sizeTick === 100 ? 3" in source, path
    assert "sizeTicks.find(tick => tick > sizeTick)" in source, path
    assert "find(tick => tick < sizeTick)" in source, path
for path,token in (
    ("apollo","notificationsReference: notificationsHubWindow"),
    ("git","notificationsReference: notificationsHubWindow"),
    ("cpu","notificationsReference: notificationsHubWindow"),
):
    assert shell.count(token)>=3, (path,"one live source bound to all three widgets")
assert "top: placement.top" in apollo and "anchors.topMargin: 0" in apollo
assert "defaultOrigin:Qt.point(Math.max(0, Math.round(((hub.screen ? hub.screen.width : 2560) - hub.implicitWidth) / 2)),0)" in apollo
assert "readonly property int frameHeight: sizeFrame.height" in apollo
assert "height: Math.min(size.height, visualBottomY)" in apollo
assert "- visualBottomGap" in apollo
assert "readonly property int effectivePanelLeftMargin:" in git
assert "resizeLevel === resizeSteps.length - 1 ? glowGutter : panelLeftMargin" in git
assert "readonly property int effectiveBottomGlowGutter:" in git
assert "panelHeight + topGlowGutter + effectiveBottomGlowGutter" in git
assert "visualBottomY - panelTopMargin - topGlowGutter" in git
assert "defaultOrigin: Qt.point(root.effectivePanelLeftMargin-root.glowGutter,root.panelTopMargin)" in git
assert "top: placement.top" in git
assert "left: placement.left" in git
assert "anchors.topMargin: root.topGlowGutter" in git
assert "readonly property int chassisRightMargin:" in cpu
assert "useDockAnchor:cpuPlusWindow.sizeTick!==100" in cpu
# #5213 reserves space for the external RCA bank in fullscreen; the
# width budget and right anchor must agree so the chassis still starts at x=1.
assert "readonly property int rcaFullscreenGutter: 38" in cpu
assert "resizeLevel === resizeSteps.length - 1 ? 1 + rcaFullscreenGutter : 220" in cpu
assert "(screen ? screen.width : 2560) - 2 - rcaFullscreenGutter" in cpu
assert "implicitWidth: sizeTick === 100 ? fullWidthBudget : normalSize.width" in cpu
assert "right: Math.max(0,(screen?.width??2560)-implicitWidth-placement.left)" in cpu
assert "defaultOrigin:Qt.point((cpuPlusWindow.screen?.width??2560)-cpuPlusWindow.chassisRightMargin-cpuPlusWindow.implicitWidth,cpuPlusWindow.defaultChassisTop)" in cpu
for screen_width in (800, 1280, 1920, 2560, 3840):
    gutter = 38
    width = screen_width - 2 - gutter
    right = 1 + gutter
    assert screen_width - width - right == 1
    assert right - 1 == gutter
assert "top: Math.max(-cpuPlusWindow.rcaTopReservation, placement.top-cpuPlusWindow.instrumentTopReservation)" in cpu
assert "readonly property int chassisBottomInset:" in cpu
assert "? Math.max(0, visualBottomGap - 3) : 12" in cpu
for pane in ("background", "sharedInstrumentPane", "targetPane", "actuatorPane"):
    fragment=cpu.split("id: "+pane,1)[1].split("anchors.bottomMargin:",1)[1]
    assert fragment.lstrip().startswith("cpuPlusWindow.chassisBottomInset"), pane
assert cpu.count("anchors.bottomMargin: cpuPlusWindow.chassisBottomInset")==4
assert "readonly property int fullscreenHeightBudget:" in cpu
assert "visualBottomY + chassisBottomInset + 3" in cpu
assert "readonly property int chassisSurfaceHeight: sizeTick === 100" in cpu
assert "chassisSurfaceHeight+instrumentTopReservation" in cpu
assert "minimumChassisTop: Math.max(0, Math.ceil(instrumentTopReservation-rcaTopReservation))" in cpu
assert "defaultChassisTop: Math.max(-3, Math.ceil(instrumentTopReservation-rcaTopReservation))" in cpu
assert "y:cpuPlusWindow.minimumChassisTop" in cpu
assert "Math.min(Math.max(1, screen ? screen.height : 1440), fullscreenHeightBudget)" in cpu
assert ": normalSize.height" in cpu
assert "readonly property int panelHeight: sizeTick === 100 ? heightBudget : normalSize.height" in git

# A layer-shell surface occupies the compositor's AVAILABLE height; the
# physical screen can be taller when the dock reserves a top strip. Regression:
# old fullscreen sizes wrongly used screen_height and overran the bottom.
for screen_height in (768, 900, 1080, 1440, 2160):
    for dock_reserve in (0, 42, 80, 120):
        for bottom_margin, inset in ((5,8),(8,8),(5,12)):
            notifications_height = screen_height - dock_reserve - bottom_margin
            target = notifications_height - inset
            # Apollo begins at visible y=0; Git begins at visible y=9.
            hub_frame = min(99999, target)
            git_frame = min(99999, max(1, target-9))
            # CPU++ visible bottom is y=-3 + outer height - bottom inset.
            cpu_bottom_inset = max(0, (bottom_margin+inset)-3)
            cpu_outer = min(99999, screen_height,
                            target + cpu_bottom_inset + 3)
            cpu_frame_bottom = -3 + cpu_outer - cpu_bottom_inset
            assert hub_frame == target
            assert 9 + git_frame == target
            assert cpu_frame_bottom == target
            assert 0 < hub_frame <= screen_height
            assert 0 < git_frame <= screen_height
            assert 0 < cpu_outer <= screen_height

# Header size controls (now one Tesseract each) ALWAYS precede the status
# indicator when one exists.
# Apollo has no LIVE badge: its controls precede EDIT and Close instead.
def first(source,token):
    at=source.find(token)
    assert at>=0,token
    return at

assert "managed: true" in time
assert "managedHeaderExtrasItem: timeHeaderExtras" in time
assert "id: stateIndicator" in time
assert "id: syncButton" in time
assert "id: timeResizeCube" not in time
assert "onManagedSizeRequested: level => timew.requestWindowSize(level)" in time
# Git now inherits canonical ordering rather than a local size row.
assert "managed: true" in git
assert "managedHeaderExtras: Component {" in git
assert "id: pageStatusText" in git
assert "id: gitResizeCube" not in git
assert "onManagedSizeRequested: level => root.requestWindowSize(level)" in git
cpu_header=cpu.split("id: cpuChrome",1)[1].split("id: cpuPlusFluoroscope",1)[0]
assert "managed: true" in cpu_header
assert "managedHeaderExtrasItem: cpuHeaderExtras" in cpu_header
assert "id: cpuPlusScanDiagnosticsButton" not in cpu_header
assert 'objectName: "cpuHeaderFluoroscopeSeat"' in cpu_header
assert "reloadSupported: false" in cpu_header
assert "managedDividerColor: Colors.cyan" in cpu_header
assert "headerButtonBottom-paintedBottom" in cpu
assert "onManagedReloadRequested: cpuPlusWindow.refreshCpuMenu()" in cpu_header
assert "onManagedCloseRequested: cpuPlusWindow.close()" in cpu_header
assert "onManagedSizeRequested: level => cpuPlusWindow.requestWindowSize(level)" in cpu_header
assert "managed: true" in apollo
assert "managedHeaderExtras: Component {" in apollo
assert "id: editButton" in apollo
assert 'label: hub.editMode ? "VIEW" : "EDIT"' in apollo
assert "onLeftClicked: hub.editMode = !hub.editMode" in apollo
assert "id: hubResizeCube" not in apollo
assert "managedBodyItem: hubColumn" in apollo
assert "parent: hubChrome.managedBodyHost" in apollo
assert "hubColumn.height - modeStrip.height" in apollo
assert "if (!hubChrome.dismissMenus())" in apollo
assert "onManagedSizeRequested: level => hub.requestWindowSize(level)" in apollo
assert "managed: true" in hub
assert "id: storedStatusRow" in hub
assert "id: notificationResizeCube" not in hub
assert "onManagedSizeRequested: level => root.requestWindowWidth(level)" in hub
assert "property bool reverseHorizontalGrowth: false" in shared
assert 'direction === "left"' in shared
assert 'direction === "up" || direction === "right"' in shared
assert 'readonly property int sizeDelta: increasing ? 1 : -1' in shared
assert "anchors.rightMargin: notificationHeaderActions.width + 22" not in hub
assert "anchors.rightMargin: 14" in hub

# Finance preview is a real pair of keyboard-navigable ActionButtons, not
# an inactive decoration. The only state mutation is a QML presentation flag.
assert 'property string selectorPreviewActive: "a"' in finance
work=finance.split("id: workArea",1)[1]
assert "WidgetContentKeyboardNavigator {" in work
assert "id: selectorPreviewRow" in work
assert "id: selectorPreviewA" in work and "id: selectorPreviewB" in work
assert work.count('keyboardActivationSignal: "leftClicked"') >= 2
assert 'selected: root.selectorPreviewActive === "a"' in work
assert 'selected: root.selectorPreviewActive === "b"' in work
assert 'onLeftClicked: root.selectorPreviewActive = "a"' in work
assert 'onLeftClicked: root.selectorPreviewActive = "b"' in work
preview=work.split("id: selectorPreviewRow",1)[1].split("// BUDGET SUB MODES:",1)[0]
assert not re.search(r"\b(?:financeBudget|Transactions|save|write|delete|remove|Process|FileView)\b",preview), "preview cannot commit financial writes"
assert "contentRoot: workArea" in work
assert "navigationActive: root.standardKeysAvailable" in work
assert "financeKeyboardAnchor.activeFocus" in work

print("Header placement, compositor-capped fullscreen geometry and Finance selector: PASS")
