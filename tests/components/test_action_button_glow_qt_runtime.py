#!/usr/bin/env python3
"""Real QML ActionButton label/glow geometry smoke, not GPU pixel certification."""

import os
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
verify_shader_pixels = os.environ.get("POST_APOLLO_X_HALO_PIXELS") == "1"
if not verify_shader_pixels:
    os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QObject, QUrl, QPoint, QPointF, Qt
from PySide6.QtTest import QTest
from PySide6.QtGui import QColor, QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickItem, QQuickWindow

app = QGuiApplication([])
with tempfile.TemporaryDirectory(prefix="quickshell-test-import-") as temp:
    # The actual WindowPanelFrame now declares cold deferred contextual
    # parts through Quickshell.LazyLoader. This bare-Qt geometry test never
    # opens those parts; give the parser a test-only cold loader interface.
    # Actual Quickshell lifecycle belongs to the native shell fixtures.
    stub = Path(temp) / "Quickshell"
    stub.mkdir()
    (stub / "qmldir").write_text(
        "module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n", encoding="utf-8"
    )
    (stub / "Stub.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
    (stub / "LazyLoader.qml").write_text(
        "import QtQuick\nItem {\n"
        "    objectName: \"geometryOnlyColdLazyLoader\"\n"
        "    default property Component coldComponent\n"
        "    property bool active: false\n"
        "    readonly property Item item: null\n"
        "    onActiveChanged: if (active) throw new Error('Geometry test must not activate a deferred widget part')\n"
        "}\n", encoding="utf-8"
    )

    engine = QQmlEngine()
    engine.addImportPath(temp)
    path = Path(__file__).resolve().with_name("action_button_glow_runtime_harness.qml")
    component = QQmlComponent(engine, QUrl.fromLocalFile(str(path)))
    if component.isError():
        raise RuntimeError("QML load: " + "; ".join(map(str, component.errors())))
    window = component.create()
    if window is None:
        raise RuntimeError("QML create: " + "; ".join(map(str, component.errors())))

    def nearly(got, expected, meaning):
        assert abs(float(got) - float(expected)) <= 0.1, (
            f"{meaning}: got {got}, expected {expected}"
        )

    def inspect(stage):
        app.processEvents()
        assert window.property("localOrigin") is True, stage
        assert window.property("customUsesFallback") is True, stage
        assert window.property("hasSource") is True, stage
        nearly(window.property("glowX"), window.property("expectedX"), stage + " x")
        nearly(window.property("glowY"), window.property("expectedY"), stage + " y")
        nearly(window.property("glowWidth"), window.property("glyphWidth"), stage + " width")
        nearly(window.property("glowHeight"), window.property("glyphHeight"), stage + " height")

    try:
        deferred = window.findChildren(QObject, "geometryOnlyColdLazyLoader")
        assert deferred and all(not o.property("active") and o.property("item") is None
                                for o in deferred), "geometry-only fixture must keep deferred contextual parts cold"
        button = window.findChild(QObject, "glowLabelButton")
        assert button is not None, "ActionButton instance was not found"
        inspect("initial")
        assert button.property("contentGlowEnabled") is True
        nearly(button.property("contentGlowIdleOpacity"), .35, "inherited idle glyph glow")
        nearly(button.property("contentGlowHoverOpacity"), .65, "inherited hover glyph glow")
        nearly(button.property("contentGlowPressedOpacity"), .85, "inherited pressed glyph glow")
        nearly(button.property("contentGlowSelectedOpacity"), 1.0, "inherited selected glyph glow")
        nearly(button.property("contentGlowRadius"), 7, "preserved glyph radius")
        nearly(button.property("contentGlowSamples"), 7, "preserved glyph samples")
        assert button.setProperty("label", "ARCHIVE / CONFIRM")
        inspect("new label")
        assert button.property("label") == "ARCHIVE / CONFIRM"
        glyph = window.property("sourceGlyph")
        assert 'ARCHIVE <font color="#ffffff">/</font> CONFIRM' in glyph.property("text")
        assert button.setProperty("width", 250)
        inspect("resized button")
        assert button.setProperty("contentPadding", 29)
        inspect("adjusted label width")
        assert button.setProperty("selected", True)
        inspect("selected")
        assert button.setProperty("selected", False)
        inspect("unselected")
        assert button.setProperty("available", False)
        inspect("unavailable")
        assert button.setProperty("available", True)
        inspect("available")

        red = window.findChild(QObject, "redActionButton")
        close = window.findChild(QObject, "redActionCloseComparison")
        normal = window.findChild(QObject, "redNormalComparison")
        custom = window.findChild(QObject, "redExplicitComparison")
        assert red and close and normal and custom
        def color(obj, prop):
            return obj.property(prop).name()
        def move(x, y):
            QTest.mouseMove(window, QPoint(x, y))
            app.processEvents()
        move(450, 210)
        assert red.property("redActionFace") is True
        assert close.property("redActionFace") is False
        assert normal.property("redActionFace") is False
        red_ink = color(red, "accentColor")
        for test_item, point, expected in (
            (red, (240, 30), color(red, "idleForegroundColor")),
            (normal, (240, 95), red_ink),
            (custom, (240, 145), color(custom, "idleForegroundColor")),
            (button, (40, 30), color(button, "hoverBorderColor")),
        ):
            idle_ink = color(test_item, "foregroundColor")
            move(*point)
            assert test_item.property("hovered"), test_item.objectName()
            assert color(test_item, "foregroundColor") == expected, test_item.objectName()
            assert color(test_item, "color") == color(test_item, "hoverFillColor")
            move(450, 210)
            assert not test_item.property("hovered"), test_item.objectName()
            assert color(test_item, "foregroundColor") == idle_ink, test_item.objectName()
        def outline(item):
            return item.findChild(QObject, "actionButtonNormalPerimeter")
        def broad(item, name):
            return item.findChild(QObject, name)
        def check_safe(item):
            assert item.property("washSafePerimeter") is True
            assert outline(item).property("active") is True
            assert not broad(item, "actionButtonBroadSoftGlow").property("visible")
            assert not broad(item, "actionButtonBroadWideGlow").property("visible")
        for item, point in ((button, (40, 30)), (normal, (240, 95))):
            check_safe(item)
            assert color(item, "color") == color(item, "idleFillColor")
            move(*point)
            assert item.property("hovered")
            assert color(item, "color") == color(item, "hoverFillColor")
            assert color(item, "activeBorderColor") == color(item, "hoverBorderColor")
            assert abs(item.property("stateContentGlowOpacity") - .65) < .001
            QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(*point))
            app.processEvents()
            assert item.property("pressed")
            assert color(item, "color") == color(item, "pressedFillColor")
            assert abs(item.property("stateContentGlowOpacity") - .85) < .001
            QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(*point))
            app.processEvents()
            assert color(item, "color") == color(item, "hoverFillColor")
            assert item.setProperty("selected", True)
            app.processEvents()
            assert color(item, "color") == color(item, "selectedFillColor")
            assert abs(item.property("stateContentGlowOpacity") - 1.0) < .001
            check_safe(item)
            move(450,210)
            assert item.setProperty("visible", False)
            app.processEvents()
            assert not outline(item).property("active")
            assert item.setProperty("visible", True)
            app.processEvents()
            assert color(item, "color") == color(item, "selectedFillColor")
            check_safe(item)
            assert item.setProperty("selected", False)
            app.processEvents()
            assert color(item, "color") == color(item, "idleFillColor")
            assert item.setProperty("keyboardSelected", True)
            app.processEvents()
            assert color(item, "color") == color(item, "keyboardSelectedFillColor")
            assert item.setProperty("keyboardSelected", False)
            app.processEvents()
            assert color(item, "color") == color(item, "idleFillColor")
        kudo = window.findChild(QObject, "kudoGlowButton")
        assert kudo is not None
        art = kudo.findChild(QObject, "soulArtwork")
        assert art is not None
        assert kudo.property("contentGlowEnabled") is False
        assert kudo.property("soulName") == "Kudo//Kudo2"
        assert kudo.property("creatorHandle") == "kudokudo1"
        for prop, expected in (
            ("contentGlowIdleOpacity", 0.35), ("contentGlowHoverOpacity", 0.65),
            ("contentGlowPressedOpacity", 0.85), ("contentGlowSelectedOpacity", 1.0),
            ("contentGlowKeyboardSelectedOpacity", 0.65),
            ("contentGlowRadius", 7), ("contentGlowSamples", 7),
        ):
            nearly(kudo.property(prop), expected, "Kudo inherited " + prop)
        def inspect_kudo(stage, extent):
            app.processEvents()
            nearly(kudo.property("artworkExtent"), extent, stage + " extent")
            nearly(art.property("width"), extent, stage + " image width")
            nearly(art.property("height"), extent, stage + " image height")
            nearly(art.property("x"), (kudo.property("width")-extent)/2, stage + " x")
            nearly(art.property("y"), (kudo.property("height")-extent)/2, stage + " y")
        move(450, 210)
        inspect_kudo("Kudo idle", 24)
        assert kudo.property("artworkGlowActive") is True
        assert kudo.setProperty("width", 42)
        inspect_kudo("Kudo resized", 36)
        assert kudo.property("artworkGlowActive") is True
        # Real pointer hover, click-to-pin, then leave; no external selected writes.
        move(180, 185)
        assert kudo.property("informationOpen") is True
        assert kudo.property("pinned") is False
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(180,185))
        app.processEvents()
        assert kudo.property("pinned") is True
        move(450, 210)
        assert kudo.property("informationOpen") is True
        assert kudo.property("selected") is True
        inspect_kudo("Kudo selected", 36)
        assert kudo.property("artworkGlowActive") is True
        assert art.property("source").toString().endswith("soul-kudo-compact-active.svg")
        assert kudo.setProperty("visible", False)
        app.processEvents()
        assert kudo.property("artworkGlowActive") is False
        assert kudo.property("pinned") is False
        assert kudo.property("informationOpen") is False
        assert kudo.setProperty("visible", True)
        inspect_kudo("Kudo reopened", 36)
        assert kudo.property("artworkGlowActive") is True
        move(180, 185)
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(180,185))
        app.processEvents()
        assert kudo.property("pinned") is True
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(180,185))
        app.processEvents()
        assert kudo.property("pinned") is False
        assert kudo.property("informationOpen") is True
        move(450, 210)
        assert kudo.property("informationOpen") is False
        inspect_kudo("Kudo closed", 36)
        # A context switch must not retain an unrelated explanation.
        move(180, 185)
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(180,185))
        app.processEvents()
        assert kudo.property("pinned") is True
        move(450, 210)
        assert kudo.setProperty("contextId", "test.other")
        app.processEvents()
        assert kudo.property("pinned") is False
        assert kudo.property("informationOpen") is False
        assert art.property("source").toString().endswith("soul-kudo-compact.svg")
        assert kudo.setProperty("available", False)
        inspect_kudo("Kudo disabled", 36)
        assert kudo.setProperty("available", True)
        assert kudo.setProperty("width", 28)
        inspect_kudo("Kudo restored size", 24)

        special = window.findChild(QObject, "deliberateBroadComparison")
        quiet = window.findChild(QObject, "quietComparison")
        assert red.property("washSafePerimeter") is True and outline(red).property("active")
        assert not broad(red, "actionButtonBroadSoftGlow").property("visible")
        assert not broad(red, "actionButtonBroadWideGlow").property("visible")
        assert red.findChild(QObject,"actionButtonWashSafeFace").isVisible()
        assert close.property("washSafePerimeter") is True and not outline(close).property("active")
        assert not broad(close, "actionButtonBroadSoftGlow").property("visible")
        assert special.property("washSafePerimeter") is False and not outline(special).property("active")
        assert broad(special, "actionButtonBroadSoftGlow").property("visible")
        assert quiet.property("washSafePerimeter") is True
        assert not outline(quiet).property("active")
        assert not broad(quiet, "actionButtonBroadSoftGlow").property("visible")
        assert not quiet.property("contentGlowEnabled")
        assert color(custom, "foregroundColor") == color(custom, "idleForegroundColor")
        assert color(red, "foregroundColor") == color(red, "idleForegroundColor")
        assert color(red, "foregroundColor") != color(red, "accentColor")
        assert color(red, "activeBorderColor") == color(red, "accentColor")
        assert color(red, "contentGlowColor") == color(red, "accentColor")
        def rendered_red_core(stage, fill_prop, foreground_prop):
            # Actual painted face + glyph core, not just the state properties.
            # The red semantic foreground must remain white on hover.
            if verify_shader_pixels:
                return  # shader-specific comparison below owns actual sampled halo
            QTest.qWait(45)
            frame=window.grabWindow();assert not frame.isNull(),stage
            ratio=frame.devicePixelRatio()
            def pixel(x,y):
                point=red.mapToScene(QPointF(x,y))
                return frame.pixelColor(round(point.x()*ratio),round(point.y()*ratio)).getRgb()[:3]
            def near_rgb(mark,expected,tolerance=20):
                return all(abs(a-b)<=tolerance for a,b in zip(mark,expected))
            face=QColor(color(red,fill_prop)).getRgb()[:3]
            ink=QColor(color(red,foreground_prop)).getRgb()[:3]
            assert near_rgb(pixel(20,8),face),(stage,pixel(20,8),face)
            assert any(near_rgb(pixel(x,y),ink) for x in range(38,102) for y in range(7,31)),(stage,"no actual glyph core",ink)
        rendered_red_core("red idle","idleFillColor","idleForegroundColor")
        idle = [red.property(k) for k in ("stateContentGlowOpacity", "stateSoftGlowOpacity", "stateWideGlowOpacity")]
        move(240, 30)
        assert red.property("hovered") is True
        assert abs(red.property("stateContentGlowOpacity") - .65) < .001
        assert color(red, "fillColor") == color(red, "hoverFillColor")
        assert color(red, "foregroundColor") == color(red, "hoverForegroundColor")
        assert color(red, "foregroundColor") == color(red, "idleForegroundColor")
        assert color(red, "foregroundColor") != color(red, "accentColor")
        assert color(red, "activeBorderColor") == color(red, "accentColor")
        rendered_red_core("red hover","hoverFillColor","hoverForegroundColor")
        QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(240,30))
        app.processEvents()
        assert red.property("pressed") is True
        assert abs(red.property("stateContentGlowOpacity") - .85) < .001
        assert color(red, "fillColor") == color(red, "pressedFillColor")
        assert color(red, "foregroundColor") == color(red, "pressedForegroundColor")
        rendered_red_core("red pressed","pressedFillColor","pressedForegroundColor")
        QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(240,30))
        app.processEvents()
        assert abs(red.property("stateContentGlowOpacity") - .65) < .001
        move(450,210)
        assert abs(red.property("stateContentGlowOpacity") - .35) < .001
        assert red.setProperty("selected", True)
        app.processEvents()
        assert color(red, "foregroundColor") == color(red, "accentColor")
        assert color(red, "fillColor") == color(red, "idleFillColor")
        assert all(red.property(k) > v for k,v in zip(
            ("stateContentGlowOpacity", "stateSoftGlowOpacity", "stateWideGlowOpacity"),idle))
        assert red.setProperty("selected", False)
        app.processEvents()
        assert color(red, "foregroundColor") == color(red, "idleForegroundColor")
        assert color(close, "foregroundColor") == color(close, "idleForegroundColor")
        assert QColor(color(close, "foregroundColor")) == QColor("#dcf3fa")
        assert color(close, "contentGlowColor") == color(close, "accentColor")
        mode = window.findChild(QObject, "hierarchyModeButton")
        glow = mode.findChild(QObject, "modePrimaryGlow")
        assert mode and glow
        def mode_strength(expected):
            app.processEvents()
            assert abs(glow.property("opacity") - expected) < .001
        mode_strength(.45)
        move(70, 185)
        assert mode.property("hovered")
        mode_strength(.75)
        QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(70,185))
        mode_strength(.95)
        QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, QPoint(70,185))
        mode_strength(.75)
        assert mode.setProperty("selected", True)
        mode_strength(1.0)
        move(450,210)
        mode_strength(1.0)
        assert mode.setProperty("selected", False)
        mode_strength(.45)

        cpu_frame = window.findChild(QObject, "cpuPlusBlackCloseFixture")
        assert isinstance(window, QQuickWindow), "test scene must expose the Qt Quick render target"
        managed_x = cpu_frame.findChild(QQuickItem, "managedHeaderClose")
        assert managed_x and managed_x.property("available")
        label = managed_x.property("label")

        def close_point(x, y):
            return managed_x.mapToScene(QPointF(x, y)).toPoint()

        def standard_backing(stage, expected):
            QTest.qWait(45)
            assert color(managed_x, "fillColor") == expected, stage
            ink = QColor("#d16041" if "hover" in stage else "#1b0623" if "press" in stage else "#dcf3fa")
            assert QColor(color(managed_x, "foregroundColor")) == ink, stage
            assert color(managed_x, "contentGlowColor") == color(managed_x, "accentColor"), stage
            assert not outline(managed_x).property("active")
            assert not broad(managed_x, "actionButtonBroadSoftGlow").property("visible")
            assert not broad(managed_x, "actionButtonBroadWideGlow").property("visible")
            image = window.grabWindow()
            assert not image.isNull(), stage + " grab"
            ratio = image.devicePixelRatio()
            def pixel(x, y):
                point = close_point(x, y)
                return image.pixelColor(round(point.x()*ratio), round(point.y()*ratio))
            face = pixel(7, 7)
            assert max(abs(a-b) for a,b in zip(face.getRgb()[:3], QColor(expected).getRgb()[:3])) <= 24, (stage, face.name())
            glyph = [pixel(x,y) for x in range(9,25) for y in range(5,27)]
            # Software raster isolates the exact painted core; the shader pass
            # below instead compares the same frame with the halo on and off.
            if not verify_shader_pixels:
                assert any(max(abs(a-b) for a,b in zip(mark.getRgb()[:3], ink.getRgb()[:3])) <= 16
                           for mark in glyph), (stage, "no expected glyph core")
            glow = managed_x.findChild(QObject, "buttonSampledArtworkGlow")
            assert glow.property("sourceAttached") and glow.property("visible")
            if verify_shader_pixels and stage == "managed CPU++ idle":
                assert managed_x.setProperty("contentGlowEnabled", False)
                QTest.qWait(90)
                plain = window.grabWindow()
                assert not plain.isNull()
                def diff(local_x, local_y):
                    point = close_point(local_x, local_y)
                    after = plain.pixelColor(round(point.x()*ratio), round(point.y()*ratio))
                    before = pixel(local_x, local_y)
                    return tuple(a-b for a,b in zip(before.getRgb()[:3], after.getRgb()[:3]))
                assert any(r > 4 and r > g + 2 and r > b + 2
                           for r,g,b in (diff(x,y) for x in range(6,28) for y in range(4,28))), (
                               stage, "no projected red light around the white cross")
                assert max(abs(c) for c in diff(3, 3)) <= 3, (stage, "red light washed across the cap")
                assert managed_x.setProperty("contentGlowEnabled", True)
                print("Managed X actual sampled red halo pixels: PASS")

        move(452, 220)
        standard_backing("managed CPU++ idle", color(managed_x, "idleFillColor"))
        center = close_point(managed_x.property("width")/2, managed_x.property("height")/2)
        move(center.x(),center.y())
        assert managed_x.property("hovered")
        standard_backing("managed CPU++ hover", color(managed_x, "hoverFillColor"))
        QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, center)
        app.processEvents()
        assert managed_x.property("pressed")
        assert managed_x.property("label") == label
        standard_backing("managed CPU++ press", color(managed_x, "pressedFillColor"))
        QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, center)
        app.processEvents()
        assert window.property("managedCloseRequests") == 1
        move(452, 220)
        assert not managed_x.property("hovered")
        standard_backing("managed CPU++ leave to idle", color(managed_x, "idleFillColor"))
        assert all(not o.property("active") and o.property("item") is None for o in deferred)
    finally:
        window.close()
        window.deleteLater()
        app.processEvents()

print("ActionButton offscreen sampled label/glow alignment: PASS")
