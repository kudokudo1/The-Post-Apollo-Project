#!/usr/bin/env python3
import os
from tempfile import TemporaryDirectory
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest

root = Path(__file__).resolve().parents[2]
pane = (root / "widgets/TimeSettingsPane.qml").read_text()
cpu = (root / "widgets/CpuPlusW.qml").read_text()
assert pane.count("TimeActionButton {") == pane.count("compactPerimeter: pane.compactActionPerimeter")
assert "id: settingsTimeBasicsPane\n            compactActionPerimeter: true" in cpu
assert "property bool compactActionPerimeter: false" in pane
app = QGuiApplication([])
engine = QQmlEngine()
imports = TemporaryDirectory()
stub = Path(imports.name) / 'Quickshell'
stub.mkdir()
(stub / 'qmldir').write_text('module Quickshell\nStub 1.0 Stub.qml\n')
(stub / 'Stub.qml').write_text('import QtQuick\nItem {}\n')
engine.addImportPath(imports.name)
component = QQmlComponent(engine)
component.setData(b"""
import QtQuick
import "../../components"
import "../../widgets" as Widgets
Window {
    visible: true; width: 220; height: 120
    property bool mounted: true
    property bool chosen: false
    property bool highlighted: false
    Loader {
        id: page
        active: mounted
        width: 80; height: 32
        sourceComponent: Widgets.TimeActionButton {
            compactPerimeter: true
            actionRole: "cancel"
            label: "CANCEL"
            selected: chosen
            contentKeyboardNavigationActive: highlighted
            contentKeyboardPrimary: highlighted
        }
    }
    Widgets.TimeActionButton {
        visible: false
        id: legacy
        actionRole: "cancel"
    }
    function check() {
        const a = page.item;
        return a && a.width === 80 && a.washSafePerimeter && !a.wideGlowEnabled
            && a.perimeterGlowEnabled && Qt.colorEqual(a.idleForegroundColor, Colors.red)
            && Qt.colorEqual(a.selectedContentGlowColor, Colors.magenta)
            && Qt.colorEqual(a.selectedFillColor, Colors.yellow)
            && Qt.colorEqual(a.selectedForegroundColor, Colors.magenta)
            && legacy.wideGlowEnabled && !legacy.washSafePerimeter;
    }
    function absent() { return page.item === null; }
}
""", QUrl.fromLocalFile(str(Path(__file__).with_name("TimePerimeterFixture.qml"))))
assert not component.isError(), [str(e) for e in component.errors()]
window = component.create()
assert window is not None
try:
    QTest.qWait(100)
    assert window.check()
    window.setProperty("highlighted", True)
    QTest.qWait(50)
    assert window.check()
    window.setProperty("chosen", True)
    window.setProperty("mounted", False)
    QTest.qWait(60)
    assert window.absent()
    window.setProperty("mounted", True)
    QTest.qWait(60)
    assert window.check()
    print("CPU++ TIME: bounded red perimeter through menu state changes; legacy unchanged")
finally:
    window.close()
