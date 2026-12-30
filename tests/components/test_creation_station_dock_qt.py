#!/usr/bin/env python3
"""Exercise real Qt SVG and the shared Projector/Creation Station buttons."""
import os
import tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")
from PySide6.QtCore import QObject, QUrl, Qt, QPoint, QRectF
from PySide6.QtGui import QImage, QPainter, QGuiApplication
from PySide6.QtSvg import QSvgRenderer
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

ROOT=Path(__file__).resolve().parents[2]
shell=(ROOT/"shell.qml").read_text()
owner=(ROOT/"widgets/CreationStationW.qml").read_text()
assert "menuOpen: creationStationWindow.menuOpen" in shell
assert "onToggleRequested: creationStationWindow.toggle()" in shell
assert "id: creationStationWindow" in shell
assert "projectorWindow.positionLeft + projectorWindow.implicitWidth + 8" not in shell
assert "dockDefaultReserve: 464" in owner
# The operator promoted former Expanded to the first preset in #5513.
# Keep the owner/dock assertion aligned with the new actual size policy;
# test_spatial_requests.cjs evaluates the full preset curve separately.
assert 'property string chassisLevel: "expanded"' in owner
assert 'const width = level === "large" ? 1760 : level === "expanded" ? 1440 : 1120;' in owner
assert 'const height = level === "large" ? 800 : level === "expanded" ? 600 : 400;' in owner
assert "Math.min(maxWidth,width)" in owner and "Math.min(maxHeight,height)" in owner
assert "Math.min(compactDockReservation, maxWidth - implicitWidth)" in owner
assert "width: root.menuOpen ? panel.width : 0" in owner
assert "height: root.menuOpen ? panel.height : 0" in owner
assert "onCloseRequested: explicitClose => root.requestClose(explicitClose)" in owner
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
# The mounted Image requests 3x oversampling and displays the aspect-fit SVG
# at 48px. Test the final raster, not only enlarged linework.
raster=QImage(144,144,QImage.Format_ARGB32)
raster.fill(Qt.transparent)
painter=QPainter(raster)
painter.setRenderHint(QPainter.Antialiasing)
renderer.render(painter,QRectF((144-144*77/128)/2,0,144*77/128,144))
painter.end()
small=raster.scaled(48,48,Qt.IgnoreAspectRatio,Qt.SmoothTransformation)
ink={"orange":0., "magenta":0., "cyan":0., "gray":0.}
for y in range(48):
    for x in range(48):
        c=small.pixelColor(x,y)
        r,g,b,a=c.red(),c.green(),c.blue(),c.alpha()
        category=("orange" if r>g*1.25 and g>b*1.7 else
                  "magenta" if r>g*1.4 and b>g*1.45 else
                  "cyan" if g>r*1.25 and b>r*1.25 else
                  "gray" if max(r,g,b)-min(r,g,b)<45 and 95<r<200 else None)
        if category:
            ink[category]+=a/255
        if x<8 or x>=40:
            assert a==0, (x,y,a)
assert ink["orange"]>45 and ink["magenta"]>68 and ink["cyan"]>110, ink
assert ink["gray"]>28, ink
print("PASS: 48px oversampled color ink and transparent margins",ink)


with tempfile.TemporaryDirectory(prefix="creation-station-qt-") as temp:
    stub=Path(temp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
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
    assert creation.property("interactive")
    assert creation.property("alternateArtworkInset")==2
    assert art.property("width")==48 and art.property("height")==48
    assert projector.property("alternateArtworkInset")==6
    assert window.findChild(QObject,"creationStationDockSpectralRear")
    assert window.findChild(QObject,"creationStationDockSpectralFront")
    rear=window.findChild(QObject,"projectorDockSpectralRear")
    front=window.findChild(QObject,"projectorDockSpectralFront")
    assert (rear.property("opacity"),front.property("opacity"))==(.40,.70)
    QTest.mouseMove(window,QPoint(50,50));QTest.qWait(30)
    assert (rear.property("opacity"),front.property("opacity"))==(.50,.80)
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,QPoint(50,50));QTest.qWait(30)
    assert (rear.property("opacity"),front.property("opacity"))==(.60,.90)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,QPoint(50,50));QTest.qWait(30)
    assert window.property("projectorClicks")==1
    assert (rear.property("opacity"),front.property("opacity"))==(.86,1.0)
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(160,50))
    assert window.property("creationClicks")==1
    assert window.property("creationOpen")
    frame=window.findChild(QObject,"creationStationWidgetFrame")
    assert frame and frame.property("visible") and frame.property("managed")
    QTest.qWait(100)
    close=frame.findChild(QObject,"managedHeaderClose")
    assert close
    from PySide6.QtCore import QPointF
    position=close.mapToScene(QPointF(close.width()/2,close.height()/2))
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(round(position.x()),round(position.y())))
    assert not window.property("creationOpen")
    assert not frame.property("visible")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(160,50))
    assert window.property("creationOpen")
    frame.forceActiveFocus()
    QTest.keyClick(window,Qt.Key_Escape)
    assert not window.property("creationOpen")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(160,50))
    assert window.property("creationOpen")
    QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,QPoint(160,50))
    assert not window.property("creationOpen")
    QTest.qWait(150)
    screenshot=os.environ.get("CREATION_STATION_TEST_CAPTURE")
    if screenshot: assert window.grabWindow().save(screenshot)
    window.close()
print("PASS: shared chassis, artwork load, distinct identifiers and standard module click signal")
