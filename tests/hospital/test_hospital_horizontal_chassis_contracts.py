#!/usr/bin/env python3
"""Source contracts for horizontally resizable, full-height Hospital chassis."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
host = (ROOT / "widgets/HospitalW.qml").read_text()
policy = (ROOT / "services/hospital/HospitalHorizontalChassisPolicy.js").read_text()
shared = (ROOT / "components/ResizeButton.qml").read_text()
base = (ROOT / "components/ActionButton.qml").read_text()
checks = []

def check(ok, description):
    if not ok:
        checks.append(description)

check('PanelWindow {' in host and 'WindowPanelFrame {' in host,
      "Hospital must resize the existing mapped PanelWindow and frame")
check('property int panelWidthTick: 0' in host
      and 'readonly property int panelWidth: CustomSize.frameAt(panelWidthTick, widthKnots).width' in host,
      "Default size and width policy must bind one window's panelWidth")
check('root.screen ? root.screen.width' in host
      and 'panelLeftMargin, glowGutter' in host,
      "Width must be clamped against the active display and glow margins")
check('function requestHospitalWidthTick(tick)' in host
      and 'panelWidthTick = tick;' in host
      and 'onManagedResizeProgressRequested: tick => root.requestHospitalWidthTick(tick)' in host
      and 'readonly property int panelWidthLevel: panelWidthTick === 100 ? 3' in host,
      "Resize progress updates width in place, and only its maximum owns the tray sentinel")
check('implicitWidth: panelWidth + glowGutter * 2' in host
      and 'width: root.panelWidth' in host
      and 'anchors.horizontalCenter: parent.horizontalCenter' in host,
      "Window and visible frame widths must share the same size state")
check('top: true' in host and 'bottom: true' in host
      and 'left: true' in host and 'right: false' in host,
      "Hospital remains left anchored and full height")
check('property int panelHeight: Math.max(1, height - frameInset * 2)' in host
      and 'height: root.panelHeight' in host,
      "Width changes must not replace compositor-controlled height")
check('visible: true' in host
      and 'width: root.menuOpen ? Math.max(0,root.width-root.clippedLeftGutter) : 0' in host
      and 'height: root.menuOpen ? root.height : 0' in host,
      "Permanent map and click-through closed input mask must remain")
cube_path = ROOT / "components/ResizeCubeButton.qml"
cube_shared = cube_path.read_text()
chrome = (ROOT / "components/WidgetChrome.qml").read_text()
check('managed: true' in host and 'id: hospitalHeaderActions' in host
      and 'managedHeaderExtrasItem: hospitalHeaderExtras' in host,
      "Shared header keeps specialist controls")
check('ResizeCubeButton {' not in host
      and chrome.count('ResizeCubeButton {') == 1
      and 'onManagedSizeRequested: level => root.requestHospitalWidth(level)' in host,
      "One shared Tesseract delegates width selection to Hospital")
check('managedWidthOptions.some' in host
      and 'widths.indexOf(width)' in host
      and 'requestHospitalWidthTick(panelWidthStops[Number(level)])' in host
      and 'keyboardOwnershipRequested();' in host,
      "Width selection rejects unavailable or duplicate display widths and retains focus")
check('objectName: "resizeCubeGlow"' in cube_shared
      and 'contentGlowEnabled: false' in cube_shared
      and 'trackLabelGlowLocally: true' in shared
      and 'safeSource: actionButton.contentGlowSource' in base,
      "Tesseract keeps stock glow")
check('elide: Text.ElideRight' in chrome
      and 'externalExtrasHost.width' in chrome,
      "Title reserves space for specialist header controls")
check('intercomButton.mapToItem(parent' in host
      and 'phoneButton.mapToItem(parent' in host,
      "Dropdown positions follow their actual shared-header anchors")
check('const HOSPITAL_WIDTH_STEPS = [744, 984, 1224, 1464]' in policy
      and 'function canStep(' in policy
      and 'function displayBudget(' in policy,
      "Four horizontal size levels must be display-clamped and no-op aware")
for forbidden in ('session-succeed', 'session-create', 'assignment-activate',
                  'px agent turn', 'orchestrate-ready'):
    check(forbidden not in policy,
          "Pure width policy cannot contain runtime commands: " + forbidden)

if checks:
    print("HOSPITAL HORIZONTAL CHASSIS // FAIL")
    for message in checks:
        print(" - " + message)
    raise SystemExit(1)
print("HOSPITAL HORIZONTAL CHASSIS // PASS // full-height mapped resize and isolated arrow controls")
