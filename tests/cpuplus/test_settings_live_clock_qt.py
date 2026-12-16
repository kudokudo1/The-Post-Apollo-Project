#!/usr/bin/env python3
"""Offscreen test of the production TIME delegate binding and exact dock art."""
import os
import re
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

repo = Path(__file__).resolve().parents[2]
shell = (repo / "shell.qml").read_text()
dock = (repo / "modules/Clock.qml").read_text()
cpu = (repo / "widgets/CpuPlusW.qml").read_text()
assert "dockClockAngles: clockDock.analogAngles" in shell
assert "new Date(clock.date.getTime() + TimeSettings.displayOffsetMs)" in dock
assert re.search(r"DockAnalogClockFace\s*\{[\s\S]*?angles: clockArea.analogAngles", dock)
start = cpu.index("                                Loader {\n                                    id: timeClockIcon")
stop = cpu.index("                                CpuPlusSettingsCategoryIcon {", start)
time_tile = cpu[start:stop]
start = dock.index("    function handAngles(date) {")
stop = dock.index("    readonly property var analogAngles:", start)
angle_fn = dock[start:stop]

app = QGuiApplication([])
engine = QQmlEngine()
comp = QQmlComponent(engine)
qml = """
import QtQuick
import "../../components"

Window {
    width: 200; height: 100; visible: true
    property int offsetMs: 0
    property int tileWidth: 55
    property bool widgetOpen: true
    property bool timeSelected: false
    property string category: "TIME"
    QtObject {
        id: clockDock
        readonly property date adjustedDate: new Date(2000, 0, 1, 2, 3, 0, offsetMs)
        readonly property var analogAngles: handAngles(adjustedDate)
        CLOCK_ANGLE_FUNCTION
    }
    QtObject {
        id: cpuPlusWindow
        property bool menuOpen: widgetOpen
        property int selectedModeIndex: 6
        property var dockClockAngles: clockDock.analogAngles
    }
    Item {
        id: subModeButton
        width: tileWidth; height: 38
        readonly property var modelData: ({key: category})
        readonly property bool isSelected: timeSelected
        Item {
            width: Math.max(0, Math.min(36, subModeButton.width - 4)); height: 38
            TIME_TILE
        }
    }
    function validSize(expected) { return timeClockIcon.item && timeClockIcon.item.width === expected && timeClockIcon.item.height === expected }
    function unloaded() { return timeClockIcon.item === null }
    function handAt(index, expected) {
        const artwork = timeClockIcon.item && timeClockIcon.item.children[index];
        return !!artwork && artwork.status === Image.Ready
            && Math.abs(artwork.transform[0].angle - expected) < 0.0001;
    }
    function officialArtwork(selected) {
        const expected = ["face","hour","minute","second","hub"];
        const children = timeClockIcon.item.children;
        if (children.length !== expected.length) return false;
        return expected.every(function(name, idx) {
            return children[idx].status === Image.Ready
                && String(children[idx].source).endsWith("/clock-s14-" + name + (selected ? "-open.svg" : ".svg"));
        });
    }
}
""".replace("CLOCK_ANGLE_FUNCTION", angle_fn).replace("TIME_TILE", time_tile)
comp.setData(qml.encode(), QUrl.fromLocalFile(str(Path(__file__).with_name("LiveClockFixture.qml"))))
assert not comp.isError(), [str(e) for e in comp.errors()]
window = comp.create()
assert window is not None, [str(e) for e in comp.errors()]
try:
    QTest.qWait(200)
    assert window.validSize(36) and window.officialArtwork(False)
    assert window.handAt(1, 61.5) and window.handAt(2, 18.0) and window.handAt(3, 0.0)
    window.setProperty("timeSelected", True)
    QTest.qWait(150)
    assert window.validSize(36) and window.officialArtwork(True)
    window.setProperty("offsetMs", 17000)
    QTest.qWait(150)
    assert window.handAt(1, 61.6416666667)
    assert window.handAt(2, 19.7) and window.handAt(3, 102.0)
    window.setProperty("tileWidth", 29)
    QTest.qWait(100)
    assert window.validSize(25) and window.officialArtwork(True) and window.handAt(3, 102.0)
    window.setProperty("timeSelected", False)
    QTest.qWait(150)
    assert window.validSize(25) and window.officialArtwork(False) and window.handAt(3, 102.0)
    window.setProperty("category", "MOUSE")
    QTest.qWait(100)
    assert window.unloaded()
    window.setProperty("category", "TIME")
    QTest.qWait(100)
    assert window.handAt(3, 102.0)
    window.setProperty("widgetOpen", False)
    QTest.qWait(100)
    assert window.unloaded()
    print("CPU++ TIME: exact dock artwork, all three hands move while mounted, unload PASS")
finally:
    window.close()
