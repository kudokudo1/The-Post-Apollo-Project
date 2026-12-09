#!/usr/bin/env python3
"""Compare real Qt Quick rendered pixels with each rear halo on/off.
Uses an RHI renderer (Mesa OpenGL in CI), not Qt Quick's software scenegraph.
This verifies the isolated component, not the operator's live compositor.
"""
import os
import tempfile
from pathlib import Path

os.environ.setdefault("QSG_RHI_BACKEND", "opengl")
os.environ.setdefault("QSG_RENDER_LOOP", "basic")

from PySide6.QtCore import QObject, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtTest import QTest

app = QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="dock-qt-test-") as temp:
    stub = Path(temp) / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine = QQmlEngine()
    engine.addImportPath(temp)
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(
        Path(__file__).resolve().with_name("dock_rear_glow_runtime_harness.qml"))))
    assert not component.isError(), component.errorString()
    window = component.create()
    assert isinstance(window, QQuickWindow), component.errorString()
    dock = window.findChild(QObject, "probeDock")
    assert dock is not None
    def capture():
        window.requestUpdate()
        QTest.qWait(300)
        image = window.grabWindow()
        assert not image.isNull(), "no rendered frame"
        assert image.width() == 240 and image.height() == 160, "unexpected pixel scale"
        return image
    def rgb(image, x, y):
        return image.pixelColor(x, y).getRgb()[:3]
    try:
        for opened in (False, True):
            assert dock.setProperty("open", opened)
            assert dock.property("activeBorderGlowColor") == dock.property("dockGlowColor")
            assert dock.setProperty("softGlowEnabled", False)
            assert dock.setProperty("wideGlowEnabled", False)
            baseline = capture()
            expected = dock.property("color").getRgb()[:3]
            assert rgb(baseline, 120, 80) == expected
            for tight, wide in ((True, False), (False, True), (True, True)):
                assert dock.setProperty("softGlowEnabled", tight)
                assert dock.setProperty("wideGlowEnabled", wide)
                image = capture()
                for x in range(62, 178, 3):
                    for y in range(52, 108, 3):
                        assert rgb(image, x, y) == rgb(baseline, x, y), (
                            "rear glow changed interior", opened, tight, wide, x, y)
                for x, y in ((60, 80), (179, 80), (120, 50), (120, 109)):
                    assert rgb(image, x, y) == rgb(baseline, x, y), (
                        "rear glow changed border", opened, tight, wide, x, y)
                assert any(rgb(image, x, y) != rgb(baseline, x, y)
                           for x in range(44, 60) for y in range(65, 95)), (
                    "rear glow did not render outside face", opened, tight, wide)
        # Compare the brighter pilot rear recipe with the historical recipe
        # while the front effect is disabled. No face or border wash allowed.
        assert dock.setProperty("open", False)
        assert dock.setProperty("borderGlowEnabled", False)
        assert dock.setProperty("softGlowEnabled", True)
        assert dock.setProperty("wideGlowEnabled", True)
        historical = capture()
        assert dock.setProperty("softGlowBlur", 20)
        assert dock.setProperty("softGlowSpread", 0)
        assert dock.setProperty("softGlowIdleOpacity", 1.0)
        pilot = capture()
        for x, y in ((60, 80), (179, 80), (120, 50), (120, 109), (120, 80)):
            assert rgb(pilot, x, y) == rgb(historical, x, y), "pilot rear changed face/border"
        assert any(rgb(pilot, x, 80) != rgb(historical, x, 80)
                   for x in range(44, 60)), "pilot rear did not change exterior"
        assert dock.setProperty("softGlowBlur", 10)
        assert dock.setProperty("softGlowSpread", 3)
        assert dock.setProperty("softGlowIdleOpacity", 0.40)
        # Front glow is independent of the accepted rear glow. Its near-edge
        # band and border may change, but the central face must not.
        for opened in (False, True):
            assert dock.setProperty("open", opened)
            for rear in (False, True):
                assert dock.setProperty("softGlowEnabled", rear)
                assert dock.setProperty("wideGlowEnabled", rear)
                assert dock.setProperty("borderGlowEnabled", False)
                baseline = capture()
                assert dock.setProperty("borderGlowEnabled", True)
                # Use a distinct tint from the rear and the crisp border.
                state_prop = "openBorderGlowColor" if opened else "normalBorderGlowColor"
                from PySide6.QtGui import QColor
                assert dock.setProperty(state_prop, QColor("#ff8800"))
                front = capture()
                def edge_energy(image):
                    return sum(max(abs(a-b) for a,b in zip(
                        rgb(image, x, y), rgb(baseline, x, y)))
                        for x in range(56, 60) for y in range(65, 95))
                energy = edge_energy(front)
                print("overglow exterior edge energy", opened, rear, energy)
                assert energy > 0, "no perimeter illumination"
                for x in range(67, 173):
                    for y in range(57, 103):
                        assert rgb(front, x, y) == rgb(baseline, x, y), (
                            "front glow washed center", opened, rear, x, y)
                for x, y in ((60, 80), (179, 80), (120, 50), (120, 109)):
                    assert rgb(front, x, y) != rgb(baseline, x, y), (
                        "overglow did not blend over border", opened, rear, x, y)
                assert any(rgb(front, x, 80) != rgb(baseline, x, 80)
                           for x in range(61, 65)), "no visible inward edge glow"
                # Reject a solid colored inner outline at full open energy.
                tint = dock.property("activeBorderGlowColor").getRgb()[:3]
                for x in (61, 62, 177, 178):
                    assert rgb(front, x, 80) != tint, (
                        "solid inner outline", opened, rear, x)
                print("inner edge RGB profile", opened, rear,
                      [rgb(front, x, 80) for x in range(60, 67)])
                assert any(rgb(front, x, 80) != rgb(baseline, x, 80)
                           for x in range(55, 60)), "no visible outward edge glow"
                assert dock.setProperty("borderEnabled", False)
                no_border = capture()
                assert dock.setProperty("borderGlowEnabled", False)
                no_glow = capture()
                assert no_border == no_glow, "glow without a border"
                assert dock.setProperty("borderEnabled", True)
        # Compare the outside diagonal of square versus rounded geometry
        # at the same opacity and tint, with each glow plane isolated.
        assert dock.setProperty("open", False)
        assert dock.setProperty("normalBorderGlowColor", QColor("#ff8800"))
        for rear_on, front_on in ((True, False), (False, True)):
            profiles = []
            for corner_radius in (0, 7):
                assert dock.setProperty("radius", corner_radius)
                assert dock.setProperty("softGlowEnabled", False)
                assert dock.setProperty("wideGlowEnabled", False)
                assert dock.setProperty("borderGlowEnabled", False)
                base = capture()
                assert dock.setProperty("softGlowEnabled", rear_on)
                assert dock.setProperty("wideGlowEnabled", rear_on)
                assert dock.setProperty("borderGlowEnabled", front_on)
                glow = capture()
                assert rgb(glow, 120, 80) == rgb(base, 120, 80)
                profiles.append(sum(max(abs(a-b) for a,b in zip(
                    rgb(glow, x, y), rgb(base, x, y)))
                    for x in range(57, 60) for y in range(47, 50)))
            print("corner energy square/rounded", rear_on, front_on, profiles)
            assert profiles[1] < profiles[0], "rounded glow retains square corner protrusion"
    finally:
        window.close()
        window.deleteLater()
        app.processEvents()
print("Dock rear glow rendered pixels: PASS")
