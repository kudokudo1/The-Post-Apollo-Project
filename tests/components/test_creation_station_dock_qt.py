#!/usr/bin/env python3
"""Exercise real Qt SVG and the shared Projector/Creation Station buttons."""
import os
import tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QUrl, Qt, QPoint
from PySide6.QtGui import QImage, QPainter, QGuiApplication
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
renderer=QSvgRenderer(str(ROOT/"assets/creation/creation-station-chair.svg"))
assert renderer.isValid()
image=QImage(770,1280,QImage.Format_ARGB32)
image.fill(Qt.transparent)
painter=QPainter(image)
painter.setRenderHint(QPainter.Antialiasing)
renderer.render(painter)
painter.end()
# Coordinates originate from the approved V34 design. Test actual alpha,
# not matching a dark background; scale the cropped production viewBox.
for x,y in [(139/6,421/6-27),(222/6,405/6-27),(288/6,389/6-27),
            (382/6,491/6-27),(467/6,471/6-27),(533/6,450/6-27),
            (74,0),(62,28),(49,61)]:
    alpha=image.pixelColor(round((x-18)*10),round((y+15)*10)).alpha()
    assert alpha==0,(x,y,alpha)
print("PASS: real Qt SVG slot and chair interiors are transparent")

with tempfile.TemporaryDirectory(prefix="creation-station-qt-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    engine=QQmlEngine();engine.addImportPath(temp)
    component=QQmlComponent(engine,QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_dock_native_harness.qml")))
    assert not component.isError(),component.errorString()
    window=component.create()
    assert window is not None,component.errorString()
    QTest.qWait(300)
    projector=window.findChild(QObject,"postApolloProjectorButton")
    creation=window.findChild(QObject,"postApolloCreationStationButton")
    assert projector and creation
    for prop in ("width","height","idleBorderColor","color","softGlowEnabled","wideGlowEnabled","perimeterGlowEnabled"):
        assert projector.property(prop)==creation.property(prop),prop
    art=creation.findChild(QObject,"alternateProjectorArtwork")
    assert art is not None
    assert creation.property("alternateArtworkReady")
    assert not projector.property("alternateArtworkSource").toString()
    assert not creation.property("interactive")
    assert window.findChild(QObject,"creationStationDockSpectralRear")
    assert window.findChild(QObject,"creationStationDockSpectralFront")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(50,50))
    assert window.property("projectorClicks")==1
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(160,50))
    assert window.property("creationClicks")==0
    QTest.qWait(150)
    screenshot=os.environ.get("CREATION_STATION_TEST_CAPTURE")
    if screenshot: assert window.grabWindow().save(screenshot)
    window.close()
print("PASS: shared chassis, artwork load, distinct identifiers and intentional no-owner activation hold")
