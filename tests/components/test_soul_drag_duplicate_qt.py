"""Actual native P6 drag duplicate."""
import os,tempfile,json
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM","offscreen")
os.environ.setdefault("QT_QUICK_BACKEND","software")
from PySide6.QtCore import QUrl,QEvent,Qt,QCoreApplication,QPointF
from PySide6.QtGui import QGuiApplication,QKeyEvent,QMouseEvent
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
    engine.load(QUrl.fromLocalFile(str(Path(__file__).with_name("soul_drag_duplicate_harness.qml").resolve())))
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
    assert window.prep() and window.addLayers(2);QTest.qWait(250)
    def point(name,fx=.5,fy=.5):
        i=find(name);return i.mapToScene(QPointF(i.width()*fx,i.height()*fy)).toPoint()
    def move(p,mods):
        event=QMouseEvent(QEvent.MouseMove,QPointF(p),QPointF(window.mapToGlobal(p)),Qt.NoButton,Qt.LeftButton,mods)
        QCoreApplication.sendEvent(window,event);QTest.qWait(100)
    def drag(src,dst,alt=False):
        m=Qt.AltModifier if alt else Qt.NoModifier
        if alt:QTest.keyPress(window,Qt.Key_Alt)
        QTest.mousePress(window,Qt.LeftButton,m,src)
        move(src+__import__('PySide6').QtCore.QPoint(0,12),m)
        move(dst,m);QTest.qWait(60)
        QTest.mouseRelease(window,Qt.LeftButton,m,dst)
        if alt:QTest.keyRelease(window,Qt.Key_Alt)
        QTest.qWait(160)
    before=layers();drag(point("soulLayerEntry_layer-2"),point("soulLayerEntry_layer-4",.5,.2),True)
    after=layers();assert [l["id"] for l in after]==["layer-1","layer-2","layer-3","layer-4","layer-5"],([l["id"] for l in before],[l["id"] for l in after],state()["notice"])
    assert after[-1]["content"]==before[1]["content"] and after[1]==before[1]
    key(Qt.Key_Z,Qt.ControlModifier);assert layers()==before
    drag(point("soulLayerEntry_layer-2"),point("soulPane6SecondRight_1"));after=layers();assert len(after)==5 and after[2]["content"]==before[1]["content"],([l["id"] for l in after],state()["notice"])
    key(Qt.Key_Z,Qt.ControlModifier);assert layers()==before
    assert window.createFolder();QTest.qWait(150);folder=state()["folders"][0]["id"]
    drag(point("soulFolderEntry_"+folder),point("soulPane6SecondRight_1"));assert len(state()["folders"])==2,state()["folders"]
    key(Qt.Key_Z,Qt.ControlModifier);assert len(state()["folders"])==1
    drag(point("soulLayerEntry_layer-2"),point("soulFolderEntry_"+folder),True)
    assert len(layers())==5 and any(l.get("folderId")==folder and l["content"]==before[1]["content"] for l in layers()),layers()
    key(Qt.Key_Z,Qt.ControlModifier);assert layers()==before
    drag(point("soulLayerEntry_layer-2"),point("soulLayerEntry_layer-4",.5,.2),False)
    assert [l["id"] for l in layers()]==["layer-1","layer-3","layer-4","layer-2"]
    key(Qt.Key_Z,Qt.ControlModifier);restored=layers();assert [dict(l,folderId=l.get("folderId","")) for l in restored]==[dict(l,folderId=l.get("folderId","")) for l in before],[(p,q) for p,q in zip(restored,before) if p!=q]
    print("SOUL_LAYER_DRAG_DUPLICATE_NATIVE_PASS actual Alt-drag insertion, drop on Add, independent content, folder and Undo")
