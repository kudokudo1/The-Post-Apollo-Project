"""Actual history buttons and adjacent normal mode backing."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication
from PySide6.QtGui import QGuiApplication,QKeyEvent
from PySide6.QtQuick import QQuickWindow
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtTest import QTest
app=QGuiApplication([]);engine=QQmlApplicationEngine()
with tempfile.TemporaryDirectory() as d:
    # Bare Qt only lacks the unused Quickshell external process boundary.
    # No renderer, document, keyboard or TextInput replacement.
    q=Path(d)/"Quickshell";q.mkdir();(q/"qmldir").write_text("module Quickshell\nsingleton Quickshell 1.0 Quickshell.qml\n")
    (q/"Quickshell.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject {function shellPath(p){return p}}\n")
    io=q/"Io";io.mkdir();(io/"qmldir").write_text("module Quickshell.Io\nProcess 1.0 Process.qml\nStdioCollector 1.0 StdioCollector.qml\n")
    (io/"Process.qml").write_text("import QtQuick\nQtObject{property bool running:false;property bool stdinEnabled:false;property var command;property var stdout;signal started();signal exited(int code);onRunningChanged:if(running)throw 'unexpected process';function write(v){throw 'unexpected write'}}\n")
    (io/"StdioCollector.qml").write_text("import QtQuick\nQtObject{property string text:''}\n")
    # CPU location service is not exercised; keep it explicitly unavailable.
    location=Path(d)/"qs"/"services"/"location";location.mkdir(parents=True)
    (location/"qmldir").write_text("module qs.services.location\nsingleton PlaceRegistry 1.0 PlaceRegistry.qml\n")
    (location/"PlaceRegistry.qml").write_text("pragma Singleton\nimport QtQuick\nQtObject{readonly property string storageState:'unavailable';readonly property var effectivePlace:null}\n")
    engine.addImportPath(d)
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_history_button_backing_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)




    from PySide6.QtCore import QPoint,QPointF
    from PySide6.QtGui import QWheelEvent
    def click(item):
        assert item.isVisible() and item.isEnabled(),item.objectName()
        p=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        assert 0<=p.x()<window.width() and 0<=p.y()<window.height(),p
        QTest.mouseClick(window,Qt.LeftButton,Qt.NoModifier,p);QTest.qWait(120)
    def color(c):return tuple(c.getRgb())
    def raster(item):
        result=item.grabToImage();QTest.qWait(200)
        image=result.image();assert not image.isNull()
        return image
    def describe(item):
        im=raster(item)
        # Sample interior near corners, away from center arrow and direct rim.
        points=[(4,4),(im.width()-5,4),(4,im.height()-5),(im.width()-5,im.height()-5)]
        return [color(im.pixelColor(x,y)) for x,y in points]
    def under(item,name):
        if item.objectName()==name:return item
        for c in item.childItems():
            got=under(c,name)
            if got is not None:return got
    def backing(item):
        assert item.property("washSafePerimeter") and item.property("perimeterGlowEnabled")
        for name in ("actionButtonBroadSoftGlow","actionButtonBroadWideGlow"):
            glow=under(item,name);assert glow is not None and not glow.isVisible(),name
    def move(item):
        pt=item.mapToScene(QPointF(item.width()/2,item.height()/2)).toPoint()
        QTest.mouseMove(window,pt);QTest.qWait(180);return pt
    def outside():
        QTest.mouseMove(window,QPoint(700,390));QTest.qWait(180)
    undo=find("soulSnapUndo");redo=find("soulSnapRedo");neighbor=find("soulSnapMode_2")
    assert window.makeEdit();QTest.qWait(200);outside()
    assert undo.property("available") and not redo.property("available")
    assert color(undo.property("foregroundColor"))==color(undo.property("decreaseAccentColor"))
    assert color(redo.property("foregroundColor"))==color(redo.property("increaseAccentColor"))
    backing(undo);backing(redo)
    neutral=describe(neighbor)
    assert describe(undo)==neutral and color(redo.property("fillColor"))==color(undo.property("fillColor"))
    assert redo.opacity()<1
    # Same existing common hover backing (not a red/green wash), and canonical
    # press backing while preserving real Undo/Redo action on release.
    move(neighbor);hover=describe(neighbor)
    pt=move(undo);assert describe(undo)==hover
    npt=move(neighbor);QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,npt);QTest.qWait(120)
    press=describe(neighbor)
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,npt);outside()
    pt=move(undo);QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pt);QTest.qWait(120)
    backing(undo);assert describe(undo)==press
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pt);QTest.qWait(180);outside()
    assert not undo.property("available") and redo.property("available") and window.property("canRedo")
    assert describe(redo)==neutral
    pt=move(redo);assert describe(redo)==hover
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,pt);QTest.qWait(120);backing(redo);assert describe(redo)==press
    QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,pt);QTest.qWait(180);outside()
    assert undo.property("available") and not redo.property("available") and window.property("canUndo")
    assert color(undo.property("foregroundColor"))==color(undo.property("decreaseAccentColor"))
    print("SOUL_HISTORY_BUTTON_BACKING_PASS native neutral/hover/press pixels equal neighboring modes, rim-only, semantic ink and actual Undo/Redo")
