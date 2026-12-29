#!/usr/bin/env python3
"""Mount default, opted-in and exempt close buttons without a live shell."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QUrl
from PySide6.QtGui import QGuiApplication, QColor
from PySide6.QtQml import QQmlEngine, QQmlComponent
from PySide6.QtTest import QTest
app = QGuiApplication([])
engine = QQmlEngine()
with TemporaryDirectory() as directory:
    module = Path(directory) / "Quickshell"
    module.mkdir()
    (module / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (module / "Stub.qml").write_text("import QtQuick\nItem {}\n")
    (module / "LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    engine.addImportPath(directory)
    component = QQmlComponent(engine)
    component.setData(b"""
import QtQuick
import "../../components"
Window {
    width: 720; height: 420; visible: true
    WindowPanelFrame { objectName: "defaultFrame"; managed: true; width: 320; height: 180 }
    WindowPanelFrame { objectName: "explicitFrame"; managed: true; managedCloseBlackBacking: true; x: 360; width: 320; height: 180 }
    WindowPanelFrame { objectName: "legacyFrame"; managed: true; managedCloseBlackBacking: false; y: 200; width: 320; height: 180 }
    CrossCloseButton { objectName: "standalone"; x: 360; y: 200 }
    ActionButton { objectName: "reference"; x: 440; y: 200 }
}
""", QUrl.fromLocalFile(str(Path(__file__).with_name("ManagedCloseFixture.qml"))))
    assert not component.isError(), [str(e) for e in component.errors()]
    window = component.create()
    assert window is not None
    QTest.qWait(150)
    def item(name):
        frame = window.findChild(QObject, name)
        assert frame is not None, name
        child = frame.findChild(QObject, "managedHeaderClose")
        assert child is not None, name
        return child
    reference = window.findChild(QObject, "reference")
    assert reference is not None
    for name in ("defaultFrame", "explicitFrame"):
        control = item(name)
        for palette in ("idleFillColor", "hoverFillColor", "pressedFillColor", "selectedFillColor"):
            assert control.property(palette) == reference.property(palette), (name, palette)
        assert not control.property("redActionFace")
        assert control.property("accentColor") != reference.property("accentColor")
        assert control.property("washSafePerimeter")
    standalone = window.findChild(QObject, "standalone")
    assert item("legacyFrame").property("pressedFillColor") == standalone.property("pressedFillColor")
    assert standalone.property("pressedFillColor") != QColor("#000000")
    window.close()
    print("Managed close matches regular action face with red accent; legacy palette preserved")
