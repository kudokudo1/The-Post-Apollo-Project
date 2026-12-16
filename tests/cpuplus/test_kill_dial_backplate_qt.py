#!/usr/bin/env python3
"""Mount both production KILL dial declarations at their two size bounds."""
import os
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

root = Path(__file__).resolve().parents[2]
console = (root / "widgets/cpuplus/CpuPlusKillResourceConsole.qml").read_text()
app = QGuiApplication([])
engine = QQmlEngine()
view = QQmlComponent(engine)
view.setData(b"""
import QtQuick
import "../../components"
Window {
    visible: true
    width: 320; height: 200
    property int allocated: 142
    SelectorDial {
        objectName: "mounted"
        width: allocated; height: 148
        preserveUnplatedDialScale: true
        selectorMode: "continuous"
    }
    SelectorDial {
        objectName: "baseline"
        visible: false
        width: allocated; height: 148
        showInstrumentChassis: false
        selectorMode: "continuous"
    }
}
""", QUrl.fromLocalFile(str(Path(__file__).with_name("KillDialFixture.qml"))))
assert not view.isError(), [str(e) for e in view.errors()]
window = view.create()
assert window is not None
try:
    for dial in ("cpuPlusPriorityDial", "cpuPlusIoPriorityDial"):
        block = console.split('objectName: "' + dial + '"', 1)[1].split("onValueRequested:", 1)[0]
        assert "preserveUnplatedDialScale: true" in block
        assert "showInstrumentChassis: false" not in block
    mounted = window.findChild(QObject, "mounted")
    baseline = window.findChild(QObject, "baseline")
    for allocated in (142, 70):
        window.setProperty("allocated", allocated)
        QTest.qWait(150)
        plate = mounted.findChild(QObject, "instrumentChassis")
        assert plate and plate.property("showScrews") and plate.property("screwsFit")
        assert plate.property("width") <= allocated
        assert mounted.property("legacyStageScale") == baseline.property("legacyStageScale")
    print("KILL dial mount: default screws fit at both widths; control scale unchanged")
finally:
    window.close()
