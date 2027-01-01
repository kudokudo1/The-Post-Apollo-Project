#!/usr/bin/env python3
"""Offscreen Qt smoke of the real CrossCloseButton: code points, 17:16 geometry,
red-recipe state glows with a non-destructive magenta press, and
source-aligned glyph glow (icon grammar section 8.0).

Optional: set CROSS_CLOSE_GRAB_DIR to save idle/hover/pressed PNG grabs.
Offscreen software grabs are not live-screen proof.
"""
import os
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QObject, QPoint, Qt, QUrl
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow  # noqa: F401 (window type for grabs)
from PySide6.QtTest import QTest

ROOT = Path(__file__).resolve().parents[2]


def near(actual, expected, label):
    assert abs(float(actual) - expected) < 0.015, (
        f"{label}: got {actual}, expected {expected}"
    )


app = QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="cross-close-button-qt-") as temp:
    # ActionButton declares the Quickshell import but does not instantiate
    # Quickshell types, so a module-only test stub is sufficient.
    stub = Path(temp) / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n", encoding="utf-8")
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")

    engine = QQmlEngine()
    engine.addImportPath(temp)
    warnings = []
    engine.warnings.connect(lambda ws: warnings.extend(str(w.toString()) for w in ws))
    harness = Path(__file__).resolve().with_name("cross_close_button_runtime_harness.qml")
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(harness)))
    if component.isError():
        raise RuntimeError("QML load: " + "; ".join(map(str, component.errors())))
    window = component.create()
    if window is None:
        raise RuntimeError("QML create: " + "; ".join(map(str, component.errors())))

    grab_dir = os.environ.get("CROSS_CLOSE_GRAB_DIR")

    try:
        button = window.findChild(QObject, "crossCloseButton")
        assert button is not None, "CrossCloseButton not found in real QML harness"

        def color(name):
            return QColor(button.property(name)).name()

        palette = {}
        for key in ("red", "white", "black", "yellow", "magenta"):
            probe = QQmlComponent(engine)
            probe.setData(
                f'import QtQuick\nimport "components"\n'
                f"QtObject {{ property color c: Colors.{key} }}".encode(),
                QUrl.fromLocalFile(str(ROOT / "probe.qml")),
            )
            obj = probe.create()
            assert obj is not None, f"Colors.{key}: " + str(probe.errors())
            palette[key] = QColor(obj.property("c")).name()

        def state(stage, fill, fg, border, glyph_glow, rim_strength, glow_color):
            app.processEvents()
            assert color("fillColor") == palette[fill], f"{stage} fill {color('fillColor')}"
            assert color("foregroundColor") == palette[fg], f"{stage} fg {color('foregroundColor')}"
            assert color("activeBorderColor") == palette[border], f"{stage} border"
            assert color("contentGlowColor") == palette[glow_color], f"{stage} glow color"
            near(button.property("effectiveContentGlowOpacity"), glyph_glow, f"{stage} glyph")
            assert not button.property("perimeterGlowEnabled")
            assert not button.property("softGlowEnabled") and not button.property("wideGlowEnabled")
            assert not button.findChild(QObject,"actionButtonBroadSoftGlow").property("visible")
            assert not button.findChild(QObject,"actionButtonBroadWideGlow").property("visible")
            rim=button.findChild(QObject,"closePrismRim")
            assert rim and rim.property("solidMode") and QColor(rim.property("solidColor")).name()==palette["red"]
            near(rim.property("strength"),rim_strength,f"{stage} actual rim")
            near(button.property("contentGlowRadius"),10,"canonical hash radius")
            near(button.property("contentGlowSamples"),9,"canonical hash samples")

        def check_alignment(stage):
            app.processEvents()
            assert window.property("sourceAligned") is True, (
                f"{stage}: the sampled glyph halo lost its exact source position"
            )

        def grab(name):
            if not grab_dir:
                return
            QTest.qWait(50)
            image = window.grabWindow()
            image.copy(24, 25, 54, 52).save(str(Path(grab_dir) / f"{name}.png"))

        label = button.property("label")
        assert [hex(ord(c)) for c in label] == ["0xf12", "0xfe0e"], label
        assert button.property("redActionFace") is True, "stock red recipe not active"
        assert button.property("destructive") is False
        assert button.property("trackLabelGlowLocally") is True
        near(button.property("width"), 34, "default width")
        near(button.property("height"), 32, "17:16 default")
        near(button.property("labelPixelSize"), 20, "label size")
        near(button.property("labelCenterOffsetY"), -2, "optical offset at 34px")

        # One-line rollback: a multiplication-sign label drops the offset.
        button.setProperty("label", chr(0xD7))
        app.processEvents()
        near(button.property("labelCenterOffsetY"), 0, "rollback glyph offset")
        button.setProperty("label", chr(0x0F12) + chr(0xFE0E))
        app.processEvents()
        near(button.property("labelCenterOffsetY"), -2, "restored offset")

        # Per-caller-width offsets (measured ink centring), then restore.
        for w, expected in ((24, -1), (25, -1), (26, -1), (27, -3), (28, -3),
                            (29, -3), (30, -2), (34, -2), (40, -2)):
            button.setProperty("width", w)
            app.processEvents()
            near(button.property("labelCenterOffsetY"), expected, f"offset at {w}px")
        button.setProperty("width", 34)
        app.processEvents()
        check_alignment("initial")

        # Actual red recipe, idle: white glyph on black, red hash and Prism rim.
        state("idle", "black", "white", "red", .84, 1.0, "red")
        grab("idle")

        # Keyboard cursor inherits the red hover glyph on yellow.
        button.setProperty("keyboardSelected", True)
        state("keyboard", "yellow", "red", "red", .84, 1.0, "red")
        check_alignment("keyboard focus")
        button.setProperty("keyboardSelected", False)

        button.setProperty("width", 51)
        near(button.property("height"), 48, "scaled ratio")
        check_alignment("resized")
        button.setProperty("width", 34)
        check_alignment("restored")

        QTest.mouseMove(window, QPoint(5, 5))
        app.processEvents()
        state("resting", "black", "white", "red", .84, 1.0, "red")

        # The one override: red glyph on the yellow hover fill.
        QTest.mouseMove(window, QPoint(50, 50))
        QTest.qWait(30)
        assert button.property("hovered") is True, "hover was not delivered"
        state("hover", "yellow", "red", "red", .84, 1.5, "red")
        check_alignment("hover")
        grab("hover")

        QTest.mousePress(window, Qt.LeftButton, Qt.NoModifier, QPoint(50, 50))
        app.processEvents()
        assert button.property("pressed") is True, "mouse press was not delivered"
        # Non-destructive dismiss: magenta fill, black glyph and border,
        # red glyph hash and boosted canonical rim, no broad shadows.
        state("pressed", "magenta", "black", "black", .85, 1.5, "red")
        assert button.property("destructive") is False
        check_alignment("pressed")
        grab("pressed")

        QTest.mouseRelease(window, Qt.LeftButton, Qt.NoModifier, QPoint(50, 50))
        app.processEvents()
        assert window.property("closeRequests") == 1, "close request not emitted exactly once"

        # Right click is not accepted.
        QTest.mouseClick(window, Qt.RightButton, Qt.NoModifier, QPoint(50, 50))
        app.processEvents()
        assert window.property("closeRequests") == 1, "right click must not close"
    finally:
        window.close()
        window.deleteLater()
        app.processEvents()

    bad = [w for w in warnings if "CrossCloseButton" in w or "ActionButton" in w]
    assert not bad, "QML warnings: " + "; ".join(bad)

print("CrossCloseButton Qt dismiss states and source-aligned glow: PASS")
