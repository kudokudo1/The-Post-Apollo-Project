#!/usr/bin/env python3
"""Source-only safety contract for the five operator-requested core windows.

Size changes must mutate only their existing QML chassis geometry and preserve
per-page editors/notifications, mapped-window behavior and close authority.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]

WINDOWS = (
    # One Tesseract per window replaces the former shrink/grow pair.
    # Notifications: grow (+1) widens, shrink (-1) narrows.
    ("widgets/ApolloHubW.qml", "hub", "stepWindowSize", "hubResizeCube",
     1, (860, 1000, 1200, 99999), (640, 700, 850, 99999)),
    ("widgets/GitW.qml", "root", "stepWindowSize", "gitResizeCube",
     1, (1000, 1120, 1360, 99999), (720, 790, 920, 99999)),
    ("widgets/CpuPlusW.qml", "cpuPlusWindow", "stepWindowSize", "cpuPlusResizeCube",
     1, (960, 1000, 1180, 99999), (834, 834, 980, 99999)),
)


def control_block(source, ident):
    lines = source.splitlines()
    hits = [i for i, line in enumerate(lines) if line.strip() == f"id: {ident}"]
    assert len(hits) == 1, (ident, hits)
    idx = hits[0]
    assert lines[idx - 1].strip() in (
        "ResizeCubeButton {", "SharedComponents.ResizeCubeButton {"), ident
    start = idx - 1
    indent = lines[start][:len(lines[start]) - len(lines[start].lstrip())]
    end = next(i for i in range(idx + 1, len(lines))
               if lines[i] == indent + "}")
    return "\n".join(lines[start:end+1])


for path, owner, func, cube_id, default, widths, heights in WINDOWS:
    source = (ROOT / path).read_text(encoding="utf-8")
    assert source.count("PanelWindow {") == 1, path
    continuous = path in ("widgets/ApolloHubW.qml", "widgets/GitW.qml", "widgets/CpuPlusW.qml")
    if continuous:
        assert "property int sizeTick: 33" in source, path
        assert "readonly property var sizeTicks: [0, 33, 67, 100]" in source, path
        assert "readonly property int resizeLevel: sizeTick === 100 ? 3" in source, path
        assert "ResizeCurve.sample(sizeTick, sizeStops)" in source, path
        assert "tesseractResizeParent: true" in source, path
        assert "tesseractResizeProgress:" in source and f"{owner}.sizeTick" in source, path
    else:
        assert f"property int resizeLevel: {default}" in source, path
    assert "readonly property var resizeSteps:" in source, path
    assert f"function {func}(delta) {{" in source, path
    func_src = source.split(f"function {func}(delta) {{", 1)[1].split("\n    }", 1)[0]
    assert "if (delta !== -1 && delta !== 1)" in func_src, path
    if continuous:
        assert "sizeTicks.find(tick => tick > sizeTick)" in func_src, path
        assert "find(tick => tick < sizeTick)" in func_src, path
        assert "return requestSizeTick(next)" in func_src, path
    else:
        assert "resizeLevel = Math.max(0, Math.min(resizeSteps.length - 1," in func_src, path
    for forbidden in ("menuOpen =", "selectedMode", "activeFilter =", "activePage =",
                      "save(", "restore(", "reload(", "close(", "refresh(",
                      "NotificationsService.", "gitService."):
        assert forbidden not in func_src, (path, forbidden)
    for w in widths:
        assert f"{w}" in source, (path, w)
    if heights is not None:
        for h in heights:
            assert f"{h}" in source, (path, h)
    assert "screen ? screen.width" in source, (path, "screen clamp")
    if path == "widgets/ApolloHubW.qml":
        assert "managed: true" in source
        assert "ResizeCubeButton {" not in source
        assert "onManagedSizeRequested: level => hub.requestWindowSize(level)" in source
        assert "managedSizeIds.indexOf(level)" in source
        assert "index >= 0 && requestSizeTick(sizeTicks[index])" in source
        assert "onManagedResizeProgressRequested: tick => hub.requestSizeTick(tick)" in source
        mutation = source.split("function requestSizeTick(tick) {", 1)[1].split("\n    }", 1)[0]
        assert "ResizeCurve.validTick(tick)" in mutation
        assert "sizeTick = tick" in mutation
        assert not any(name in mutation for name in (
            "layout =", "editMode =", "menuOpen =", "NotificationsService.", "refresh("))
    elif path == "widgets/GitW.qml":
        assert "managed: true" in source
        assert "SharedComponents.ResizeCubeButton {" not in source
        assert "onManagedSizeRequested: level => root.requestWindowSize(level)" in source
        assert "managedSizeIds.indexOf(level)" in source
        assert "index >= 0 && requestSizeTick(sizeTicks[index])" in source
        assert f"onManagedResizeProgressRequested: tick => {owner}.requestSizeTick(tick)" in source
        request = source.split("function requestSizeTick(tick) {", 1)[1].split("\n    }", 1)[0]
        assert "sizeTick = tick" in request and "ResizeCurve.validTick(tick)" in request
        assert not any(term in request for term in (
            "gitService.", "refresh(", "save(", "activePage =", "menuOpen ="))
    elif path == "widgets/CpuPlusW.qml":
        assert "managed: true" in source
        assert "ResizeCubeButton {" not in source
        assert "onManagedSizeRequested: level => cpuPlusWindow.requestWindowSize(level)" in source
        assert "managedSizeIds.indexOf(level)" in source
        assert "index >= 0 && requestSizeTick(sizeTicks[index])" in source
        assert f"onManagedResizeProgressRequested: tick => {owner}.requestSizeTick(tick)" in source
        request = source.split("function requestSizeTick(tick) {", 1)[1].split("\n    }", 1)[0]
        assert "sizeTick = tick" in request and "ResizeCurve.validTick(tick)" in request
        assert not any(term in request for term in (
            "gitService.", "refresh(", "save(", "activePage =", "menuOpen ="))
    else:
        block = control_block(source, cube_id)
        assert "managementEnabled: true" in block, (path, cube_id)
        assert f"canShrink: {owner}.resizeLevel > 0" in block, (path, cube_id)
        assert f"canGrow: {owner}.resizeLevel < {owner}.resizeSteps.length - 1" in block, (path, cube_id)
        assert "onResizeStepRequested: (delta) => {" in block, (path, cube_id)
        grow_at = block.index("if (delta > 0 && canGrow) {")
        shrink_at = block.index("} else if (delta < 0 && canShrink) {")
        assert grow_at < block.index(f"{owner}.{func}(1);") < shrink_at, (path, cube_id)
        assert shrink_at < block.index(f"{owner}.{func}(-1);"), (path, cube_id)
        assert not any(f"{x}:" in block for x in ("label", "accentColor", "labelPixelSize"))
    if path in ("widgets/TimeW.qml", "widgets/ApolloHubW.qml", "widgets/GitW.qml",
                "widgets/notifications/NotificationsHubW.qml"):
        assert "visible: true" in source, (path, "mapped window")
        assert "mask: Region {" in source, (path, "closed input mask")
    else:
        assert "visible: menuOpen" in source, (path, "CPU original lifecycle")


time = (ROOT / "widgets/TimeW.qml").read_text(encoding="utf-8")
assert time.count("PanelWindow {") == 1
assert "managed: true" in time and "ResizeCubeButton {" not in time
assert "property int resizeTick: 0" in time
assert "CustomSize.frameAt(resizeTick, resizeKnots)" in time
assert "onManagedSizeRequested: level => timew.requestWindowSize(level)" in time
assert "onManagedResizeProgressRequested: tick => timew.requestWindowSizeTick(tick)" in time
sizing = time.split("function requestWindowSizeTick(tick) {",1)[1].split("\n    }",1)[0]
assert "if (!menuOpen || !placement.ready || placement.dimensionLocked || !CustomSize.validTick(tick) || tick === resizeTick)" in sizing
assert "resizeTick = tick;" in sizing
assert not any(call in sizing for call in ("save(", "restore(", "reload(", "close(", "selectedMode"))
assert "visible: true" in time and "mask: Region {" in time


notification = (ROOT / "widgets/notifications/NotificationsHubW.qml").read_text(encoding="utf-8")
assert "managed: true" in notification
assert "tesseractResizeParent: true" in notification
assert "property int widthTick: CustomSize.stops[1]" in notification
assert "[480, 520, 680, 840]" in notification
assert "onManagedSizeRequested: level => root.requestWindowWidth(level)" in notification
assert "onManagedResizeProgressRequested: tick => root.requestWidthTick(tick)" in notification
assert "CustomSize.frameAt(widthTick, widthKnots).width, maxPanelWidth" in notification
assert "visible: true" in notification and "mask: Region {" in notification
assert "id: storedCountNumber" in notification
assert "id: storedStatusRow" in notification
assert 'managedCloseAccessibleName: "Close Notifications Hub"' in notification
assert "onManagedCloseRequested: root.close()" in notification
assert "function close() {\n        menuOpen = false;\n    }" in notification
# Stored card deletion uses the actual exact-target Burn receipt, not Close.
burn = notification.split("id:notificationBurn\n", 1)[1].split("// ===== NOTIFICATION TITLE", 1)[0]
assert "burnTargetKey:JSON.stringify([notificationEntry.notificationId,notificationEntry.eventRevision])" in burn
assert "root.dismissNotification(exact[0],exact[1])" in burn
assert "notificationBurn.finishBurn(key,token,ok" in burn
assert "root.close()" not in burn
dismiss = notification.split("function dismissNotification(notificationId, expectedRevision)",1)[1].split("\n    }",1)[0]
assert "if(Number(entry.eventRevision||0)!==expectedRevision)return false;" in dismiss
assert "menuOpen =" not in dismiss
# The hub still uses a compositor-controlled full-height PanelWindow.
for item in ("top: true", "bottom: true", "right: true",
             "implicitWidth: root.panelWidth"):
    assert item in notification, item
assert "implicitHeight: root.panelWidth" not in notification

shared = (ROOT / "components/ResizeButton.qml").read_text(encoding="utf-8")
close = (ROOT / "components/CloseButton.qml").read_text(encoding="utf-8")
for item in ("pressedFillColor: accentColor", "pressedForegroundColor: Colors.black",
             'direction === "right" ? "⮞"', 'direction === "up" ? "⮝"'):
    assert item in shared, item
for item in ('label: "×"', "pressedFillColor: Colors.magenta",
             "pressedForegroundColor: Colors.black"):
    assert item in close, item

print("Core chassis resize + Notifications whole-hub close contracts: PASS")
