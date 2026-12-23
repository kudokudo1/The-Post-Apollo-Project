#!/usr/bin/env python3
"""Rendered Apollo Hub dock ornament: finite H6 glint without geometry changes."""
import tempfile
from pathlib import Path

from PySide6.QtCore import QObject, QPoint, QUrl, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

app = QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="hub-glint-qt-") as temp:
    stub = Path(temp) / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine = QQmlEngine()
    engine.addImportPath(temp)
    component = QQmlComponent(engine)
    component.setData(b"""
import QtQuick
import QtQuick.Window
import "../../modules" as Modules

Window {
    width: 260; height: 140
    visible: true; color: "#121212"
    Modules.ApolloHub {
        objectName: "probeHub"
        x: 70; y: 45; width: implicitWidth; height: implicitHeight
        onToggleRequested: menuOpen = !menuOpen
        // Isolate the actual ornament's pixels from existing sampled halos.
        // Geometry, click routing and state colors remain those of the dock.
        contentGlowEnabled: false
        softGlowEnabled: false
        wideGlowEnabled: false
        borderGlowEnabled: false
    }
}
""", QUrl.fromLocalFile(str(Path(__file__).resolve().with_name("hub_glint_harness.qml"))))
    assert not component.isError(), component.errorString()
    window = component.create()
    assert isinstance(window, QQuickWindow), component.errorString()
    dock = window.findChild(QObject, "probeHub")
    mark = window.findChild(QObject, "apolloHubMark")
    assert dock is not None and mark is not None

    def capture():
        window.requestUpdate()
        app.processEvents()
        image = window.grabWindow()
        assert not image.isNull(), "no rendered frame"
        return image

    def geometry():
        return tuple(dock.property(k) for k in ("width", "height")) + tuple(
            mark.property(k) for k in ("x", "y", "width", "height"))

    def assert_rest():
        assert not dock.property("ornamentGlintRunning")
        assert dock.property("ornamentGlint") == 0
        assert dock.property("ornamentInk") == dock.property("foregroundColor")

    def assert_pixels_only_in_star(active, settled):
        changed = [(x, y) for y in range(active.height()) for x in range(active.width())
                   if active.pixel(x, y) != settled.pixel(x, y)]
        assert changed, "no star ornament pixel changed"
        assert all(x >= 113 for x, _ in changed), "glint changed non-star pixels"

    try:
        QTest.mouseMove(window, QPoint(10, 10))
        QTest.qWait(500)
        assert_rest()
        original_geometry = geometry()
        assert original_geometry[:2] == (113, 50)
        # Real hover on the existing shared mouse area, not a synthetic animation call.
        QTest.mouseMove(window, QPoint(125, 70))
        QTest.qWait(90)
        assert dock.property("hovered") and dock.property("ornamentGlintRunning")
        assert dock.property("ornamentInk") != dock.property("foregroundColor")
        hover_active = capture()
        assert geometry() == original_geometry
        QTest.qWait(500)
        assert_rest()
        hover_settled = capture()
        assert_pixels_only_in_star(hover_active, hover_settled)
        QTest.qWait(450)
        assert_rest()  # no repeated glitter while the pointer remains
        assert capture() == hover_settled

        # Real click opens the actual ApolloHub dock via its existing signal.
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier,
                         QPoint(125, 70))
        QTest.qWait(90)
        assert dock.property("menuOpen") and dock.property("ornamentGlintRunning")
        selected_ink = dock.property("foregroundColor")
        pulse_ink = dock.property("ornamentInk")
        assert selected_ink.name().lower() == "#c74ec7"
        assert pulse_ink != selected_ink and abs(pulse_ink.hsvHue() - selected_ink.hsvHue()) <= 8
        open_active = capture()
        assert geometry() == original_geometry
        QTest.qWait(500)
        assert_rest()
        open_settled = capture()
        assert_pixels_only_in_star(open_active, open_settled)

        # Closing/rapid re-opening or disabling motion cannot leave a live effect.
        assert dock.setProperty("menuOpen", False)
        assert_rest()
        assert dock.setProperty("menuOpen", True)
        assert dock.property("ornamentGlintRunning")
        assert dock.setProperty("ornamentGlintEnabled", False)
        assert_rest()
        assert dock.setProperty("menuOpen", False)
        assert dock.setProperty("menuOpen", True)
        assert_rest()
        assert geometry() == original_geometry
        assert dock.setProperty("ornamentGlintEnabled", True)
        assert dock.setProperty("menuOpen", False)
        assert dock.setProperty("menuOpen", True)
        assert dock.property("ornamentGlintRunning")
        assert dock.setProperty("visible", False)
        assert_rest()
    finally:
        window.close()
        window.deleteLater()
        app.processEvents()
print("ApolloHub H6 glint rendered pixels / bounded lifecycle: PASS")
