"""Actual native P6 range selection and Space drag."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_range_scroll_harness.qml").resolve())))
    assert engine.rootObjects();window=engine.rootObjects()[0];QTest.qWait(250)
    def find(name):
        items=[window.contentItem()]
        while items:
            i=items.pop()
            if i.objectName()==name:return i
            items.extend(i.childItems())
        raise AssertionError(name)





    import base64,subprocess,sys
    def state():return json.loads(window.state())
    def layers():return state()["layers"]
    def key(k,mods=Qt.NoModifier):QTest.keyClick(window,k,mods);QTest.qWait(130)
    def click(name,mods=Qt.NoModifier):
        i=find(name);p=i.mapToScene(QPointF(i.width()/2,i.height()/2)).toPoint()
        QTest.mouseClick(window,Qt.LeftButton,mods,p);QTest.qWait(120)
    def exported():
        assert window.exportImage()
        for _ in range(160):
            QTest.qWait(35)
            v=window.property("exportTile")
            if v:
                return base64.b64decode(v.toVariant()["rgba"])
        raise AssertionError(window.property("error"))
    def px(data,x,y):return tuple(data[(y*120+x)*4:(y*120+x)*4+4])
    assert window.prep() and window.addLayers(4);QTest.qWait(300)
    click("soulLayerEntry_layer-2"); originals=layers()
    click("soulLayerEntry_layer-5",Qt.ShiftModifier)
    assert set(state()["selection"])=={f"layer-{i}" for i in range(2,6)} and state()["selected"]=="layer-2",state()["selection"]
    click("soulLayerEntry_layer-4",Qt.ControlModifier)
    assert set(state()["selection"])=={"layer-2","layer-3","layer-5"}
    click("soulLayerEntry_layer-1",Qt.ControlModifier|Qt.ShiftModifier)
    assert set(state()["selection"])=={"layer-1","layer-2","layer-3","layer-5"} and layers()==originals
    assert window.addLayers(12);window.compact();QTest.qWait(350)
    ls=find("soulPane6List");ls.forceActiveFocus();assert ls.hasActiveFocus()
    before=state();ls.setProperty("contentY",ls.property("originY"));QTest.qWait(100);y=ls.property("contentY")
    QTest.keyPress(window,Qt.Key_Space);QTest.qWait(100)
    pan=find("soulPane6SpacePan");assert pan.isVisible()
    a=pan.mapToScene(QPointF(pan.width()/2,pan.height()-18)).toPoint()
    b=pan.mapToScene(QPointF(pan.width()/2,18)).toPoint()
    QTest.mousePress(window,Qt.LeftButton,Qt.NoModifier,a);assert pan.property("pressed")
    QTest.mouseMove(window,b,160);QTest.mouseRelease(window,Qt.LeftButton,Qt.NoModifier,b);QTest.keyRelease(window,Qt.Key_Space);QTest.qWait(100)
    assert ls.property("contentY")>y+30 and not pan.isVisible(),(y,ls.property("contentY"))
    assert state()==before
    field=find("deleteTextInput");field.forceActiveFocus();field.setProperty("cursorPosition",3);key(Qt.Key_Space)
    assert field.property("text")=="abc " and not pan.isVisible() and state()==before
    print("SOUL_LAYER_RANGE_SCROLL_NATIVE_PASS actual Shift range, Ctrl toggles, Ctrl+Shift extend, Space drag, protected text, no artwork or selection mutation during scroll")
