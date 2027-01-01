#!/usr/bin/env python3
"""Source contract for the Tesseract (ResizeCubeButton) chassis rollout.

Every former ResizeButton down/up (or narrow/widen) pair is now ONE managed
ResizeCubeButton: left click / wheel up = grow, right click / wheel down =
shrink, middle click / hold = menuRequested. Each cube keeps its owner's
callbacks and gates each direction with that direction's former limit.
ResizeButton.qml itself stays untouched as the rollback target.
This intentionally does not replace chart navigation, download or scroll arrows.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]

# (source, cube id, shrink limit, grow limit, shrink callback, grow callback)
CONTROLS = (
    ("widgets/cpuplus/CpuPlusMemoryActuatorPane.qml", "infoResizeCube", "root.infoSizeLevel > 0", "root.infoSizeLevel < 2", "root.infoSizeLevel -= 1;", "root.infoSizeLevel += 1;"),
)
# Trash keeps its compact 28px cube; every other host uses the stock 34px.
COMPACT_WIDTHS = {}


def block_at_id(source, ident):
    lines = source.splitlines()
    indices = [i for i, line in enumerate(lines) if line.strip() == f"id: {ident}"]
    assert len(indices) == 1, f"unique control {ident}: {len(indices)}"
    idx = indices[0]
    assert idx > 0 and re.fullmatch(r"(?:\w+\.)?ResizeCubeButton \{", lines[idx - 1].strip()), ident
    start = idx - 1
    indent = lines[start][: len(lines[start]) - len(lines[start].lstrip())]
    for end in range(idx + 1, len(lines)):
        if lines[end] == indent + "}":
            return "\n".join(lines[start : end + 1])
    raise AssertionError(f"unclosed resize component {ident}")


seen_sources = {}
for path, ident, can_shrink, can_grow, shrink, grow in CONTROLS:
    source = seen_sources.setdefault(path, (ROOT / path).read_text(encoding="utf-8"))
    assert not re.search(r"(?m)^\s*(?:\w+\.)?ResizeButton \{", source), (path, "pair remains")
    assert len(re.findall(r"(?m)^\s*(?:\w+\.)?ResizeCubeButton \{", source)) == 1, (path, "one cube")
    block = block_at_id(source, ident)
    assert "managementEnabled: true" in block, (path, ident, "management gestures")
    assert f"readonly property bool canShrink: {can_shrink}" in block, (path, ident, "shrink limit")
    assert f"readonly property bool canGrow: {can_grow}" in block, (path, ident, "grow limit")
    assert "available: canShrink || canGrow" in block, (path, ident, "availability")
    assert "onResizeStepRequested: (delta) => {" in block, (path, ident, "signal")
    grow_at = block.index("if (delta > 0 && canGrow) {")
    shrink_at = block.index("} else if (delta < 0 && canShrink) {")
    assert grow_at < block.index(grow) < shrink_at < block.index(shrink), (path, ident, "callbacks")
    assert "onLeftClicked:" not in block and "onRightClicked:" not in block, (path, ident)
    # Stock Tesseract identity: no per-caller label, color, glow or height.
    assert not re.search(r"(?m)^\s*(?:label|accentColor|height|\w*Color|\w*Glow\w*):", block), (path, ident, "presentation override")
    if path in COMPACT_WIDTHS:
        assert COMPACT_WIDTHS[path] in block, (path, ident, "compact width")
    else:
        assert not re.search(r"(?m)^\s*width:", block), (path, ident, "stock 34px width")
    if path in ("widgets/FinanceW.qml", "widgets/HospitalW.qml"):
        assert block.count("root.keyboardOwnershipRequested();") == 2, (path, ident, "focus")


# A source-wide audit catches old labeled chassis arrows in any QML host.
# Do not flag unrelated arrow controls for lists, downloads or chart navigation.
legacy = []
for directory in ("widgets", "modules", "components"):
    for path in (ROOT / directory).rglob("*.qml"):
        lines = path.read_text(encoding="utf-8").splitlines()
        for i, line in enumerate(lines):
            if line.strip() != "ActionButton {":
                continue
            indent = line[: len(line) - len(line.lstrip())]
            for j in range(i + 1, len(lines)):
                if lines[j] == indent + "}":
                    block = "\n".join(lines[i : j + 1])
                    if re.search(r'(?m)^\s*label:\s*"[↑↓←→⮜⮝⮟➤⮞]"', block) and re.search(
                        r'\b(?:collapseChassis|expandChassis|stepChassis|stepHospitalWidth)\s*\(', block
                    ):
                        legacy.append(f"{path.relative_to(ROOT)}:{i + 1}")
                    break
assert not legacy, "Legacy chassis ActionButtons remain: " + ", ".join(legacy)

# Only these reviewed local, non-chassis arrow controls use the primitive.
# Audit exact behaviors and counts; any new or changed caller still fails.
local_arrows = {
    "widgets/CreationStationPalettePane.qml": (
        "creationStationUndoSwatch", "creationStationRedoSwatch", "creationStationChannel_"),
    "widgets/CreationStationEditorHistoryButtons.qml": (
        'rail.namePrefix+"Undo"', 'rail.namePrefix+"Redo"'),
    "widgets/CreationStationAnimationStudio.qml": (
        "creationStationStarterPrevious", "creationStationStarterNext"),
}
seen = {name: [] for name in local_arrows}
remaining = []
for directory in ("widgets", "modules", "components"):
    for path in (ROOT / directory).rglob("*.qml"):
        rel = str(path.relative_to(ROOT))
        lines = path.read_text(encoding="utf-8").splitlines()
        for i,line in enumerate(lines):
            if not re.fullmatch(r"\s*(?:\w+\.)?(?:ResizeButton|CreationStationArrowButton) \{", line):
                continue
            indent = line[:len(line)-len(line.lstrip())]
            end = next(j for j in range(i+1,len(lines)) if lines[j]==indent+"}")
            block = "\n".join(lines[i:end+1])
            if rel == "widgets/CreationStationArrowButton.qml":
                assert line.strip()=="ResizeButton {"
                assert all(token in block for token in ("washSafePerimeter: true", "wideGlowEnabled: false", "contentGlowBehindInk: true", "contentGlowRadius: 3"))
                continue
            matches = [name for name in local_arrows.get(rel,()) if name in block]
            if len(matches)!=1 or re.search(r"\b(?:requestWindowSize|requestChassisTick|stepWindowSize|resizeLevel|sizeTick|managedSizeRequested)\b",block):
                remaining.append(f"{rel}:{i+1}")
            else:
                assert line.strip()=="CreationStationArrowButton {", (rel, line)
                seen[rel].append(matches[0])
                if rel.endswith("PalettePane.qml"):
                    assert ("draft.undoEdit()" in block or "draft.redoEdit()" in block
                            or ("draft.undoChannel(" in block and "draft.redoChannel(" in block))
                elif rel.endswith("HistoryButtons.qml"):
                    assert "rail.owner.undoEdit()" in block or "rail.owner.redoEdit()" in block
                else:
                    assert "studio.starterIndex=" in block and "Recipe.beginnerPresets.length" in block
assert not remaining, "Unreviewed ResizeButton callers remain: " + ", ".join(remaining)
assert seen == {name:list(ids) for name,ids in local_arrows.items()}

# ResizeButton.qml is untouched: it is the rollback target.

shared = (ROOT / "components/ResizeButton.qml").read_text(encoding="utf-8")
assert "property color decreaseAccentColor: Colors.orange" in shared
assert 'property color increaseAccentColor: "#A46AFF"' in shared
assert 'label: direction === "left" ? "⮜"' in shared
assert 'direction === "up" ? "⮝"' in shared
assert 'direction === "right" ? "⮞"' in shared
assert '"➤"' not in shared, "legacy right glyph must not return"
assert '"⮟"' in shared
assert "pressedFillColor: accentColor" in shared
assert "pressedBorderColor: Colors.black" in shared
assert "pressedForegroundColor: Colors.black" in shared

# Company now inherits the single managed chassis cube. Verify the entire
# gesture -> chrome -> frame -> owner router chain, not a duplicate control.
company = (ROOT / "widgets/CompanyNetworkW.qml").read_text(encoding="utf-8")
frame = (ROOT / "components/WindowPanelFrame.qml").read_text(encoding="utf-8")
chrome = (ROOT / "components/WidgetChrome.qml").read_text(encoding="utf-8")
assert "ResizeCubeButton {" not in company
assert "ResizeButton {" not in company
assert "TesseractMenu {" not in company
assert "managed: true" in company
assert "currentSize: root.chassisLevel" in company
assert "CompanyChassisPolicy.levels.map" in company
assert 'onManagedSizeRequested: level => root.submitSpatial("size", {level: level})' in company
assert "if (!companyFrame.dismissMenus()) root.menuOpen = false" in company
assert "positionSupported: true" not in company
assert chrome.count("ResizeCubeButton {") == 1
assert chrome.count("TesseractMenu {") == 1
cube = block_at_id(chrome, "cube")
# A local Control Tray routes clicks to the active page; standard windows
# retain grow/shrink gestures and cannot accidentally use the tray path.
assert "property Item managedContextControlsHost: null" in frame
assert "contextualControlsHost: panelFrame.managedContextControlsHost" in frame
assert "managedContextControlsHost:" not in company
assert "useLocalTrayTools: contextualControlsHost?.localPopupActions === true" in chrome
assert "managementEnabled: !root.useLocalTrayTools" in cube
assert "onResizeStepRequested: delta => { if (!root.useLocalTrayTools) root.stepSize(delta); }" in cube
assert "onMenuRequested: if (root.contextActive)" in cube
assert 'if (root.useLocalTrayTools) { root.activateTrayTool("tesseract"); return; }' in cube
assert 'onLeftClicked: if (root.useLocalTrayTools) root.activateTrayTool("tesseract")' in cube
assert "onRightClicked:" not in cube
# Opted-in molded keys use the common header socket; flat headers and
# material-only headers retain the canonical cube footprint.
assert "enlargedPlasticKeys: !!headerPlasticMaterial && !headerPlasticKeepsGeometry" in chrome
assert "headerPlasticKeepsGeometry: panelFrame.managedHeaderPlasticKeepsGeometry" in frame
assert re.findall(r"(?m)^\s*width:\s*([^\n]+)", cube) == [
    "root.roundTrayActions ? 33 : root.enlargedPlasticKeys ? 42 : implicitWidth"
]
assert re.findall(r"(?m)^\s*height:\s*([^\n]+)", cube) == [
    "root.roundTrayActions ? width : root.enlargedPlasticKeys ? 40 : width * 16 / 17"
]
canonical_cube = (ROOT / "components/ResizeCubeButton.qml").read_text(encoding="utf-8")
assert "implicitWidth: 34" in canonical_cube
assert "implicitHeight: 32" in canonical_cube
assert re.findall(r"(?m)^\s*(\w*Glow\w*):\s*([^\n]+)", cube) == [
    ("interiorGlowEnabled", "root.interiorGlowEnabled"),
    ("roundMoldedRimGlow", "root.roundTrayActions")
]
assert not re.search(r"(?m)^\s*(?:label|accentColor|\w*Color):", cube)
assert "Math.max(0, Math.min(sizeOptions.length - 1," in chrome
assert "next !== sizeIndex && requestSize(sizeOptions[next].id)" in chrome
assert "!contextActive || !geometryReady || dimensionLocked" in chrome
assert "!sizeOptions.some(option => option.id === level)" in chrome
assert "onSizeRequested: level => root.requestSize(level)" in chrome
assert "active: panelFrame.managed" in frame
assert "currentSize: panelFrame.currentSize" in frame
assert "sizeOptions: panelFrame.sizeOptions" in frame
assert "onSizeRequested: level => panelFrame.managedSizeRequested(level)" in frame

finance = (ROOT / "widgets/FinanceW.qml").read_text(encoding="utf-8")
assert "managed: true" in finance
assert "ResizeCubeButton {" not in finance
assert "FinanceChassisPolicy.financeLevels.map" in finance
assert "onManagedSizeRequested: level => root.requestChassisLevel(level)" in finance
assert "FinanceChassisPolicy.financeLevels.indexOf(level) < 0" in finance
assert "chassisLevel = level;\n        customSizeTick = -1;\n        keyboardOwnershipRequested();" in finance

camera = (ROOT / "widgets/CameraW.qml").read_text(encoding="utf-8")
assert "managed: true" in camera
assert "ResizeCubeButton {" not in camera
assert "FinanceChassisPolicy.levels.map" in camera
assert "onManagedSizeRequested: level => camera.requestChassisLevel(level)" in camera
assert "FinanceChassisPolicy.levels.indexOf(level) < 0" in camera

tasks = (ROOT / "widgets/TasksW.qml").read_text(encoding="utf-8")
assert "managed: true" in tasks
assert "ResizeCubeButton {" not in tasks
assert "root.managedSizeIds.map" in tasks
assert "onManagedSizeRequested: level => root.requestChassisLevel(level)" in tasks
assert "onManagedResizeProgressRequested: tick => root.requestChassisTick(tick)" in tasks

trash = (ROOT / "modules/Trash.qml").read_text(encoding="utf-8")
assert "managed: true" in trash
assert "ResizeCubeButton {" not in trash
assert "sizeOptions: trashLauncher.chassisSizes.map" in trash
assert "onManagedSizeRequested: level => trashLauncher.requestChassisSize(level)" in trash
assert "onManagedResizeProgressRequested: tick => trashLauncher.requestSizeTick(tick)" in trash

git = (ROOT / "widgets/GitW.qml").read_text(encoding="utf-8")
assert "managed: true" in git
assert "SharedComponents.ResizeCubeButton {" not in git
assert "onManagedSizeRequested: level => root.requestWindowSize(level)" in git
assert "managedSizeIds.indexOf(level)" in git

actuator = seen_sources["widgets/cpuplus/CpuPlusMemoryActuatorPane.qml"]
assert "height: Math.max(26, infoResizeCube.height)" in actuator, "INFO row fits the 34x32 cube"
assert "width: Math.max(0,parent.width-60)" in actuator, "readout leaves cube 34 + close 26"

print(f"Universal chassis resize rollout PASS: {len(CONTROLS)} controls in {len(seen_sources)} hosts")

hospital = (ROOT / "widgets/HospitalW.qml").read_text(encoding="utf-8")
assert "managed: true" in hospital
assert "ResizeCubeButton {" not in hospital
assert "onManagedSizeRequested: level => root.requestHospitalWidth(level)" in hospital
assert "managedWidthOptions.some" in hospital

notifications = (ROOT / "widgets/notifications/NotificationsHubW.qml").read_text(encoding="utf-8")
assert "managed: true" in notifications
assert "ResizeCubeButton {" not in notifications
assert "onManagedSizeRequested: level => root.requestWindowWidth(level)" in notifications
assert "managedWidthIds.indexOf(level)" in notifications

apollo = (ROOT / "widgets/ApolloHubW.qml").read_text(encoding="utf-8")
assert "managed: true" in apollo
assert "ResizeCubeButton {" not in apollo
assert "onManagedSizeRequested: level => hub.requestWindowSize(level)" in apollo
assert 'managedSizeIds: ["compact", "standard", "large", "fullscreen"]' in apollo
assert "managedSizeIds.indexOf(level)" in apollo

timew = (ROOT / "widgets/TimeW.qml").read_text(encoding="utf-8")
assert "managed: true" in timew
assert "ResizeCubeButton {" not in timew
assert "onManagedSizeRequested: level => timew.requestWindowSize(level)" in timew
assert 'managedSizeIds: ["compact", "expanded", "tall", "large"]' in timew
assert "tesseractResizeParent: true" in timew
assert "tesseractResizeProgress: timew.resizeTick" in timew
assert "onManagedResizeProgressRequested: tick => timew.requestWindowSizeTick(tick)" in timew
assert "managedSizeIds.indexOf(level)" in timew

weather = (ROOT / "widgets/weather/WeatherStationW.qml").read_text(encoding="utf-8")
assert "managed: true" in weather
assert "ResizeCubeButton {" not in weather
assert "onManagedSizeRequested: level => weatherStation.requestChassisSize(level)" in weather
assert "ChassisSize.levels.indexOf(level) < 0" in weather
assert "currentSize: weatherStation.chassisLevel" in weather

cpu = (ROOT / "widgets/CpuPlusW.qml").read_text(encoding="utf-8")
assert "managed: true" in cpu
assert "ResizeCubeButton {" not in cpu
assert "onManagedSizeRequested: level => cpuPlusWindow.requestWindowSize(level)" in cpu
assert "managedSizeIds.indexOf(level)" in cpu

forest = (ROOT / "widgets/ForestW.qml").read_text(encoding="utf-8")
assert "managed: true" in forest
assert "ResizeCubeButton {" not in forest
assert "currentSize: String(root.chassisLevel)" in forest
assert "onManagedSizeRequested: level => root.requestHeaderSize(level)" in forest
assert '!/^[0-3]$/.test(level)' in forest
assert "index >= ForestSizing.stages.length" in forest
assert "chassisLevel = index;" in forest
assert all(f'{{ id: "{n}", label:' in forest for n in range(4))
