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
        # Front glow is independent of the accepted rear glow. Its near-edge
        # band may change, but the central face and authored border must not.
        for opened in (False, True):
            assert dock.setProperty("open", opened)
            for rear in (False, True):
                assert dock.setProperty("softGlowEnabled", rear)
                assert dock.setProperty("wideGlowEnabled", rear)
                assert dock.setProperty("borderGlowEnabled", False)
                baseline = capture()
                assert dock.setProperty("borderGlowSourceWidth", 1)
                assert dock.setProperty("borderGlowEnabled", True)
                thin = capture()
                assert dock.setProperty("borderGlowSourceWidth", 3)
                front = capture()
                # Quantify the added illumination instead of accepting
                # any nonzero change. Compare the near-edge band against
                # the same rear-only baseline.
                def edge_energy(image):
                    return sum(max(abs(a-b) for a,b in zip(
                        rgb(image, x, y), rgb(baseline, x, y)))
                        for x in range(56, 60) for y in range(65, 95))
                thin_energy, thick_energy = edge_energy(thin), edge_energy(front)
                print("overglow edge energy", opened, rear, thin_energy, thick_energy)
                assert thick_energy > thin_energy, "thicker source did not strengthen exterior glow"
                for x in range(67, 173):
                    for y in range(57, 103):
                        assert rgb(front, x, y) == rgb(baseline, x, y), (
                            "front glow washed center", opened, rear, x, y)
                for x, y in ((60, 80), (179, 80), (120, 50), (120, 109)):
                    assert rgb(front, x, y) == rgb(baseline, x, y), "border recolored"
                assert any(rgb(front, x, 80) != rgb(baseline, x, 80)
                           for x in range(61, 65)), "no visible inward edge glow"
                # Reject a fully opaque copy of the 3px source inside the
                # authored 1px border at full open energy.
                tint = dock.property("activeBorderGlowColor").getRgb()[:3]
                for x in (61, 62, 177, 178):
                    assert rgb(front, x, 80) != tint, (
                        "unblurred source reproduced inside border", opened, rear, x)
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
    finally:
        window.close()
        window.deleteLater()
        app.processEvents()
print("Dock rear glow rendered pixels: PASS")
