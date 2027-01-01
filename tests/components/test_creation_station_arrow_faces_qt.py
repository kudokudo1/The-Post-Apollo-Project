#!/usr/bin/env python3
"""Actual Canvas, Machine Universal and Animation Studio arrow faces and actions."""
import os,tempfile
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QObject,QPoint,QPointF,QUrl,Qt
from PySide6.QtGui import QGuiApplication,QColor
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest
ROOT=Path(__file__).resolve().parents[2]
app=QGuiApplication([])
with tempfile.TemporaryDirectory() as tmp:
    stub=Path(tmp)/"Quickshell";stub.mkdir()
    (stub/"qmldir").write_text("module Quickshell\nStub 1.0 Stub.qml\nLazyLoader 1.0 LazyLoader.qml\n")
    (stub/"Stub.qml").write_text("import QtQuick\nItem {}\n")
    (stub/"LazyLoader.qml").write_text("import QtQuick\nLoader { id: deferred; default property alias body: deferred.sourceComponent }\n")
    eng=QQmlApplicationEngine();eng.addImportPath(tmp)
    eng.load(QUrl.fromLocalFile(str(ROOT/"tests/components/creation_station_arrow_faces_harness.qml")))
    assert eng.rootObjects()
    win=eng.rootObjects()[0]
    QTest.qWait(220)
    def seek(obj,name):
        if obj.objectName()==name:return obj
        if isinstance(obj,QQuickItem):
            for child in obj.childItems():
                result=seek(child,name)
                if result:return result
        return None
    def find(name):
        obj=win.findChild(QObject,name) or seek(win.contentItem(),name)
        assert obj is not None,name
        return obj
    def pos(item,x=None,y=None):
        p=item.mapToScene(QPointF(item.width()/2 if x is None else x,item.height()/2 if y is None else y))
        return QPoint(round(p.x()),round(p.y()))
    def click(item):
        QTest.mouseClick(win,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(100)
    def idle():
        QTest.mouseMove(win,QPoint(1,1));QTest.qWait(140)
    def sample(item,x,y):
        p=pos(item,x,y);image=win.grabWindow()
        return image.pixelColor(round(p.x()*image.devicePixelRatio()),round(p.y()*image.devicePixelRatio())).name().upper()
    def check_arrow(item):
        assert item.property("enabled"),item.objectName()
        assert item.property("washSafePerimeter") and item.property("perimeterGlowEnabled")
        assert not item.property("wideGlowEnabled") and item.property("contentGlowBehindInk")
        assert item.property("contentGlowRadius")==3
        item.setProperty("focus",False);idle()
        assert item.property("fillColor")==QColor("#1B0623"),item.objectName()
        # Opposite face corners are outside the glyph halo; no broad wash.
        for x,y in [(3,3),(item.width()-4,3),(3,item.height()-4),(item.width()-4,item.height()-4)]:
            assert sample(item,x,y)=="#1B0623",(item.objectName(),x,y,sample(item,x,y))
        QTest.mouseMove(win,pos(item));QTest.qWait(120)
        assert item.property("fillColor")==QColor("#F2BE4E")
        assert sample(item,3,3)=="#F2BE4E",(item.objectName(),sample(item,3,3))
        QTest.mousePress(win,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(70)
        assert item.property("fillColor")==item.property("accentColor")
        QTest.mouseRelease(win,Qt.LeftButton,Qt.NoModifier,pos(item));QTest.qWait(100)
    click(find("creationStationMode_surface"))
    canvas=find("creationStationCanvasDraft")
    for width in (1120,690):
        win.resize(width,760);QTest.qWait(120)
        original=canvas.property("logicalWidth")
        assert canvas.setDimension("width",original+10)
        QTest.qWait(70)
        undo=find("creationStationCanvasHistoryUndo");redo=find("creationStationCanvasHistoryRedo")
        check_arrow(undo);assert canvas.property("logicalWidth")==original
        check_arrow(redo);assert canvas.property("logicalWidth")==original+10
    win.resize(1120,760);QTest.qWait(100)
    click(find("creationStationMode_actions"));universal=find("creationStationUniversalPane")
    specimen=find("creationStationUniversalCloseSpecimen")
    for width in (1120,690):
        win.resize(width,760);QTest.qWait(150)
        original=specimen.width()
        universal.adjust(1);QTest.qWait(70)
        assert specimen.width()==original+1
        check_arrow(find("creationStationUniversalHistoryUndo"));assert specimen.width()==original
        check_arrow(find("creationStationUniversalHistoryRedo"));assert specimen.width()==original+1
    win.setProperty("studioView",True);QTest.qWait(150)
    studio=find("creationStationAnimationStudio")
    for width in (1120,690):
        win.resize(width,760);QTest.qWait(120)
        original=studio.property("starterIndex")
        check_arrow(find("creationStationStarterNext"));assert studio.property("starterIndex")!=original
        check_arrow(find("creationStationStarterPrevious"));assert studio.property("starterIndex")==original
    print("CREATION_STATION_ARROW_FACES_PASS real Canvas and Machine undo/redo, Animation navigation; 1120/690 dark corners, hover and press")
